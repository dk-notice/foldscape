import AVFoundation
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Foldscape

/// Movie files (step 14b): each codec writes every frame at `n ÷ rate`, and a player shows
/// the PNGs' colours (read back colour-managed, as QuickTime does).
@Suite(.tags(.gpu))
struct MovieTests {
    static let width = 128, height = 96, rate = 4

    /// Grey steps 0…255 on top, colour patches in the middle, and a bottom band whose
    /// brightness is `frame × 60` so a read-back frame shows which frame it is.
    static let greys = (0..<16).map { $0 * 17 }
    static let colours: [(UInt8, UInt8, UInt8)] = [
        (255, 0, 0), (0, 255, 0), (0, 0, 255), (0, 255, 255),
        (255, 0, 255), (255, 255, 0), (230, 120, 40), (200, 150, 120),
    ]

    static func frameImage(_ frame: Int, bits: Int) throws -> CGImage {
        let bytesPerPixel = bits / 2  // 4 or 8: RGBX
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: bits,
            bytesPerRow: width * bytesPerPixel, space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
                | (bits == 16 ? CGBitmapInfo.byteOrder16Little.rawValue : 0)
        ))
        func fill(_ r: Int, _ g: Int, _ b: Int, _ rect: CGRect) {
            context.setFillColor(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
            context.fill(rect)
        }
        // CoreGraphics puts y = 0 at the bottom: the band first, then colours, greys on top.
        fill(frame * 60, frame * 60, frame * 60, CGRect(x: 0, y: 0, width: width, height: 32))
        for (i, c) in colours.enumerated() {
            fill(Int(c.0), Int(c.1), Int(c.2), CGRect(x: i * 16, y: 32, width: 16, height: 32))
        }
        for (i, g) in greys.enumerated() {
            fill(g, g, g, CGRect(x: i * 8, y: 64, width: 8, height: 32))
        }
        return try #require(context.makeImage())
    }

    static func writeFrames(bits: Int, count: Int, in folder: URL) throws -> [URL] {
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try (0..<count).map { frame in
            let url = folder.appending(path: "frame_\(frame).png")
            let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, try frameImage(frame, bits: bits), nil)
            guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
            return url
        }
    }

    /// The movie's frame `n`, colour-managed into sRGB like a player shows it.
    static func readBack(_ movie: URL, frame: Int, rate: Int = rate) async throws -> PixelImage {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: movie))
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let image = try await generator.image(at: CMTime(value: Int64(frame), timescale: CMTimeScale(rate))).image
        return try #require(PixelImage(image: image))
    }

    /// Largest channel difference at the pixel (x, y from the top) from the expected colour.
    static func difference(_ image: PixelImage, _ x: Int, _ y: Int, _ expected: (Int, Int, Int)) -> Int {
        let i = (y * image.width + x) * 4
        let (b, g, r) = (Int(image.bytes[i]), Int(image.bytes[i + 1]), Int(image.bytes[i + 2]))
        return max(abs(r - expected.0), abs(g - expected.1), abs(b - expected.2))
    }

    static func makeFolder(_ name: String) -> URL {
        FileManager.default.temporaryDirectory.appending(path: "FoldscapeMovieTests-\(name)-\(UUID().uuidString)")
    }

    static func makeMovie(_ codec: MovieWriter.Codec, in folder: URL) async throws -> URL {
        let frames = try writeFrames(bits: codec.bitsPerChannel, count: 4, in: folder)
        let movie = folder.appending(path: "movie.\(codec.fileExtension)")
        try await MovieWriter.write(frames: frames, to: movie, codec: codec, width: width, height: height, frameRate: rate)
        return movie
    }

    @Test(arguments: [MovieWriter.Codec.h264, .hevc10, .prores])
    func movieHasEveryFrameOnTimeInThePNGsColours(codec: MovieWriter.Codec) async throws {
        let folder = Self.makeFolder("\(codec)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let movie = try await Self.makeMovie(codec, in: folder)
        try await MovieWriter.check(movie, frames: 4, frameRate: Self.rate)

        // Tolerance: ProRes is nearly lossless; H.264/HEVC compress, but flat patches survive.
        // Tagging the Rec.709 curve instead fails this in every codec (tried while building 14b).
        let track = try #require(try await AVURLAsset(url: movie).loadTracks(withMediaType: .video).first)
        let format = try #require(try await track.load(.formatDescriptions).first)
        let transfer = CMFormatDescriptionGetExtension(format, extensionKey: kCMFormatDescriptionExtension_TransferFunction)
        #expect(transfer as? String == kCMFormatDescriptionTransferFunction_sRGB as String)
        if codec == .hevc10 {
            let bits = CMFormatDescriptionGetExtension(format, extensionKey: kCMFormatDescriptionExtension_BitsPerComponent)
            #expect(bits as? Int == 10)
        }
        let tolerance = codec == .prores ? 3 : 5
        for frame in 0..<4 {
            let image = try await Self.readBack(movie, frame: frame)
            let band = frame * 60
            #expect(Self.difference(image, 64, 80, (band, band, band)) <= tolerance, "frame \(frame) not at \(frame) ÷ rate")
            guard frame == 1 else { continue }
            for (i, g) in Self.greys.enumerated() {
                #expect(Self.difference(image, i * 8 + 4, 16, (g, g, g)) <= tolerance, "grey \(g)")
            }
            for (i, c) in Self.colours.enumerated() {
                #expect(Self.difference(image, i * 16 + 8, 48, (Int(c.0), Int(c.1), Int(c.2))) <= tolerance, "colour \(i)")
            }
        }
    }

    @Test func checkCatchesAShortMovie() async throws {
        let folder = Self.makeFolder("short")
        defer { try? FileManager.default.removeItem(at: folder) }
        let movie = try await Self.makeMovie(.h264, in: folder)
        await #expect(throws: MovieWriter.Failure.self) { try await MovieWriter.check(movie, frames: 5, frameRate: Self.rate) }
    }

    /// A one-frame movie still lasts one frame (the session is ended at frames ÷ rate).
    @Test func aOneFrameMovieLastsOneFrame() async throws {
        let folder = Self.makeFolder("one")
        defer { try? FileManager.default.removeItem(at: folder) }
        let frames = try Self.writeFrames(bits: 16, count: 1, in: folder)
        let movie = folder.appending(path: "movie.mov")
        try await MovieWriter.write(frames: frames, to: movie, codec: .prores, width: Self.width, height: Self.height, frameRate: Self.rate)
        try await MovieWriter.check(movie, frames: 1, frameRate: Self.rate)
    }

    /// A size the encoder can't take is an ordinary error, not a crash (AVFoundation raises an
    /// Objective-C exception for it), and the dialog knows the limit.
    @Test func tooBigIsAnErrorNotACrash() async throws {
        #expect(VideoRenderSettings.Format.h264.movieMaxSide == 4096)
        let folder = Self.makeFolder("big")
        defer { try? FileManager.default.removeItem(at: folder) }
        let frames = try Self.writeFrames(bits: 8, count: 1, in: folder)
        await #expect(throws: MovieWriter.Failure.self) {
            try await MovieWriter.write(frames: frames, to: folder.appending(path: "movie.mp4"), codec: .h264,
                                        width: 4112, height: 2304, frameRate: Self.rate)
        }
    }

    @Test func cancellingLeavesNoMovie() async throws {
        let folder = Self.makeFolder("cancel")
        defer { try? FileManager.default.removeItem(at: folder) }
        let frames = try Self.writeFrames(bits: 8, count: 4, in: folder)
        let movie = folder.appending(path: "movie.mp4")
        let task = Task {
            try await MovieWriter.write(frames: frames, to: movie, codec: .h264, width: Self.width, height: Self.height,
                                        frameRate: Self.rate, progress: { done in
                if done == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            })
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(FileManager.default.fileExists(atPath: movie.path) == false)
    }

    @Test func checkHonoursCancellation() async throws {
        let folder = Self.makeFolder("check-cancel")
        defer { try? FileManager.default.removeItem(at: folder) }
        let movie = try await Self.makeMovie(.h264, in: folder)
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try await MovieWriter.check(movie, frames: 4, frameRate: Self.rate)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
