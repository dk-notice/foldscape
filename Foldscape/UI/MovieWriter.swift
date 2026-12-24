import AVFoundation
import CoreGraphics
import ImageIO
import VideoToolbox

/// Turns a video's PNG frames into a movie file with AVFoundation's hardware encoders
/// (step 14b). The frames stay the safe copy: a movie is only ever made from finished frames,
/// so a stopped or failed encode loses nothing and is simply run again.
///
/// **Colour:** our PNGs are sRGB. The movie is tagged Rec.709 primaries (the same red, green
/// and blue as sRGB) and matrix, with the **sRGB transfer curve** rather than Rec.709's. Tagged
/// with the Rec.709 curve, QuickTime shows our mid-tones lighter than the PNGs (Apple displays
/// that curve as gamma ≈ 1.96, the "QuickTime gamma shift"); with the sRGB tag QuickTime,
/// Photos and Safari show exactly the PNGs' colours (`MovieTests` reads frames back to check).
///
/// Works off the main thread (`@concurrent`): reading and encoding a 4K frame takes tens of
/// milliseconds, and the window must stay responsive.
nonisolated enum MovieWriter {
    enum Codec: Equatable, Sendable {
        /// 8-bit, from 8-bit frames: plays anywhere.
        case h264
        /// 10-bit Main10, from 16-bit frames: smaller than H.264 and no banding in smooth
        /// gradients (owner chose 10-bit only, 2026-11-30).
        case hevc10
        /// ProRes 422 HQ, from 16-bit frames: for editing.
        case prores

        /// nil for the PNG sequences.
        init?(_ format: VideoRenderSettings.Format) {
            switch format {
            case .png, .png16: return nil
            case .h264: self = .h264
            case .hevc10: self = .hevc10
            case .prores: self = .prores
            }
        }

        /// Constant quality (0–1) for H.264 and HEVC: the file size follows the picture, so
        /// noisy, detailed frames get the bits they need. No quality choice in the dialog (owner
        /// agreed). The two scales differ: measured on the fly-around clip at 128 samples, these
        /// both leave a mean error of about 1.7/255 (invisible); HEVC 0.85 spent twice the bytes
        /// for 1.1/255. Lower settings start to smear the fine detail.
        var quality: Double {
            switch self {
            case .h264: 0.85
            case .hevc10: 0.75
            case .prores: 1  // not used: ProRes has its own fixed quality
            }
        }

        var fileType: AVFileType { self == .prores ? .mov : .mp4 }
        var fileExtension: String { self == .prores ? "mov" : "mp4" }
        /// The frames' bits per channel the encoder is fed.
        var bitsPerChannel: Int { self == .h264 ? 8 : 16 }
    }

    /// The colour tags every movie carries (see the type's comment).
    static var colourProperties: [String: Any] { [
        AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
        AVVideoTransferFunctionKey: AVVideoTransferFunction_IEC_sRGB,
        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
    ] }

    enum Failure: LocalizedError {
        case unreadableFrame(URL)
        case encoder(String)
        case checkFailed(String)

        var errorDescription: String? {
            switch self {
            case .unreadableFrame(let url): "frame “\(url.lastPathComponent)” couldn’t be read"
            case .encoder(let message): "the movie couldn’t be written (\(message))"
            case .checkFailed(let message): "the finished movie didn’t check out (\(message))"
            }
        }
    }

    /// Writes `frames` (PNG files, in order) as a movie at `url`, frame `i` at `i ÷ frameRate`
    /// seconds. Replaces any file at `url`. On failure or cancellation the half-written file is
    /// removed. `progress` gets the number of frames encoded so far.
    @concurrent
    static func write(frames: [URL], to url: URL, codec: Codec, width: Int, height: Int, frameRate: Int,
                      progress: @escaping @Sendable (Int) -> Void = { _ in }) async throws {
        try? FileManager.default.removeItem(at: url)
        do {
            try await encode(frames: frames, to: url, codec: codec, width: width, height: height,
                             frameRate: frameRate, progress: progress)
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    private static func encode(frames: [URL], to url: URL, codec: Codec, width: Int, height: Int, frameRate: Int,
                               progress: @Sendable (Int) -> Void) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: codec.fileType)
        let settings = outputSettings(codec, width, height, frameRate)
        // Settings the encoder can't take (a size past the hardware encoder's limit) make
        // AVAssetWriterInput raise an Objective-C exception, which would crash the app.
        guard writer.canApply(outputSettings: settings, forMediaType: .video) else {
            throw Failure.encoder("\(width) × \(height) is too big for this format")
        }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        let pixelFormat = codec.bitsPerChannel == 8 ? kCVPixelFormatType_32BGRA : kCVPixelFormatType_64RGBALE
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: pixelFormat,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
        ])
        guard writer.canAdd(input) else { throw Failure.encoder("unsupported settings") }
        writer.add(input)
        guard writer.startWriting() else { throw Failure.encoder(writer.error?.localizedDescription ?? "couldn’t start") }
        writer.startSession(atSourceTime: .zero)

        do {
            for (index, frame) in frames.enumerated() {
                try Task.checkCancellation()
                while !input.isReadyForMoreMediaData {
                    try Task.checkCancellation()
                    guard writer.status == .writing else {
                        throw Failure.encoder(writer.error?.localizedDescription ?? "the encoder stopped")
                    }
                    try await Task.sleep(for: .milliseconds(5))
                }
                let buffer = try pixelBuffer(from: frame, pool: adaptor.pixelBufferPool, codec: codec, width: width, height: height)
                guard adaptor.append(buffer, withPresentationTime: CMTime(value: Int64(index), timescale: CMTimeScale(frameRate))) else {
                    throw Failure.encoder(writer.error?.localizedDescription ?? "a frame was refused")
                }
                progress(index + 1)
            }
        } catch {
            writer.cancelWriting()
            throw error
        }
        // Ends the movie at frames ÷ rate, so the last frame lasts a whole frame rather than
        // whatever the writer would guess.
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: Int64(frames.count), timescale: CMTimeScale(frameRate)))
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw Failure.encoder(writer.error?.localizedDescription ?? "it didn’t finish")
        }
    }

    private static func outputSettings(_ codec: Codec, _ width: Int, _ height: Int, _ frameRate: Int) -> [String: Any] {
        var settings: [String: Any] = [
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoColorPropertiesKey: colourProperties,
        ]
        switch codec {
        case .h264:
            settings[AVVideoCodecKey] = AVVideoCodecType.h264
            settings[AVVideoCompressionPropertiesKey] = [
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoQualityKey: codec.quality,
                AVVideoExpectedSourceFrameRateKey: frameRate,
            ] as [String: Any]
        case .hevc10:
            settings[AVVideoCodecKey] = AVVideoCodecType.hevc
            settings[AVVideoCompressionPropertiesKey] = [
                AVVideoProfileLevelKey: kVTProfileLevel_HEVC_Main10_AutoLevel as String,
                AVVideoQualityKey: codec.quality,
                AVVideoExpectedSourceFrameRateKey: frameRate,
            ] as [String: Any]
        case .prores:
            settings[AVVideoCodecKey] = AVVideoCodecType.proRes422HQ
        }
        return settings
    }

    /// One frame drawn into a pixel buffer in the movie's colours: an sRGB context, so an sRGB
    /// PNG goes in unchanged, and the buffer tagged like the movie, so the encoder's RGB → YCbCr
    /// step uses the Rec.709 matrix and no curve conversion.
    private static func pixelBuffer(from frame: URL, pool: CVPixelBufferPool?, codec: Codec, width: Int, height: Int) throws -> CVPixelBuffer {
        guard let source = CGImageSourceCreateWithURL(frame as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.width == width, image.height == height
        else { throw Failure.unreadableFrame(frame) }
        var made: CVPixelBuffer?
        guard let pool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made) == kCVReturnSuccess, let buffer = made else {
            throw Failure.encoder("no pixel buffer")
        }
        CVBufferSetAttachment(buffer, kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2, .shouldPropagate)
        CVBufferSetAttachment(buffer, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_sRGB, .shouldPropagate)
        CVBufferSetAttachment(buffer, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2, .shouldPropagate)

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let bitmapInfo = codec.bitsPerChannel == 8
            ? CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            : CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder16Little.rawValue
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height,
                                      bitsPerComponent: codec.bitsPerChannel, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                      space: space, bitmapInfo: bitmapInfo)
        else { throw Failure.encoder("no drawing context") }
        context.interpolationQuality = .none
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return buffer
    }

    /// What a movie file itself says it holds.
    struct Description: Equatable, Sendable {
        var width: Int
        var height: Int
        var frameRate: Double
        var seconds: Double
        var frames: Int
        /// The video's four-character type: `avc1` (H.264), `hvc1` (HEVC), `apch` (ProRes 422 HQ).
        var codec: String
    }

    /// Opens a movie and reads what it holds, counting its frames to the end, so a truncated
    /// file fails.
    @concurrent
    static func describe(_ url: URL) async throws -> Description {
        try Task.checkCancellation()
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw Failure.checkFailed("no video track")
        }
        try Task.checkCancellation()
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        guard reader.startReading() else { throw Failure.checkFailed(reader.error?.localizedDescription ?? "unreadable") }
        var count = 0
        do {
            while let sample = output.copyNextSampleBuffer() {
                try Task.checkCancellation()
                count += CMSampleBufferGetNumSamples(sample)
            }
        } catch {
            reader.cancelReading()
            throw error
        }
        try Task.checkCancellation()
        guard reader.status == .completed else { throw Failure.checkFailed(reader.error?.localizedDescription ?? "unreadable") }
        let duration = try await asset.load(.duration).seconds
        let (size, rate, formats) = try await track.load(.naturalSize, .nominalFrameRate, .formatDescriptions)
        try Task.checkCancellation()
        let type = formats.first.map { CMFormatDescriptionGetMediaSubType($0) } ?? 0
        let codec = String(decoding: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: type >> $0) }, as: UTF8.self)
        return Description(width: Int(size.width.rounded()), height: Int(size.height.rounded()),
                           frameRate: (Double(rate) * 1000).rounded() / 1000, seconds: duration, frames: count, codec: codec)
    }

    /// Opens a finished movie and checks it holds `frames` video frames lasting `frames ÷
    /// frameRate` seconds: read back to the end, so a truncated file fails. Frames are deleted
    /// only after this passes.
    @concurrent
    static func check(_ url: URL, frames: Int, frameRate: Int) async throws {
        let movie = try await describe(url)
        guard movie.frames == frames else { throw Failure.checkFailed("\(movie.frames) of \(frames) frames") }
        let expected = Double(frames) / Double(frameRate)
        guard abs(movie.seconds - expected) < 0.5 / Double(frameRate) else {
            throw Failure.checkFailed("\(movie.seconds) s instead of \(expected) s")
        }
    }
}
