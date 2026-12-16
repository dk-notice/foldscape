import CoreGraphics
import Foundation
import ImageIO
import Metal

/// Turns a final render's sum of samples into a file: the same present pass as the window
/// (so the same look), read back from the GPU, then written with Apple's ImageIO.
///
/// | Format | Present pass writes | File |
/// |---|---|---|
/// | PNG | the picture, 8-bit sRGB (the GPU encodes) | 8-bit sRGB PNG, scene inside |
/// | PNG 16-bit | the picture, sRGB-encoded by the shader, 16-bit | 16-bit sRGB PNG, scene inside |
/// | HDR (HEIC) | the 16-bit picture, and again with HDR highlights stretched to `hdrHeadroom` | HEIC: the picture, plus a gain map from the two, scene inside |
/// | OpenEXR | the light before the tone curve, 16-bit float | linear-sRGB EXR, scene in a `.json` beside it |
///
/// For the HDR file ImageIO is given our own ordinary picture as the base, so screens without
/// HDR show exactly the PNG's look; left to itself it tone maps the HDR picture its own way,
/// which came out noticeably darker (measured).
enum FinalImage {
    /// How much brighter than white the HDR file's highlights go: the window's cap
    /// (`ViewportRenderer.maxHeadroom`).
    nonisolated static let hdrHeadroom = ViewportRenderer.maxHeadroom
    nonisolated static let hdrQuality = 0.95

    /// How CoreGraphics reads one present pass's pixels.
    nonisolated struct Layout {
        var width: Int
        var height: Int
        var bitsPerComponent: Int
        var bytesPerPixel: Int
        var bitmapInfo: UInt32
        var colourSpace: CFString
        /// Above 1 for an HDR picture: how far past white it goes.
        var headroom: Float = 1
    }

    /// A finished present pass: a texture in shared memory the GPU is done with, and its layout.
    /// A reference type so `takeImage()` can drop the GPU texture immediately after copying pixels
    /// to CPU memory, rather than keeping both GPU textures and CPU copies resident across
    /// `CGImageDestinationFinalize()` (saving hundreds of MB at 8K HDR).
    /// Unchecked: `present` waits for the GPU to finish writing before handing the picture to
    /// `encode`, which consumes it once off the main thread.
    nonisolated final class Picture: @unchecked Sendable {
        private var texture: MTLTexture?
        let layout: Layout

        init(texture: MTLTexture, layout: Layout) {
            self.texture = texture
            self.layout = layout
        }

        /// Copies the pixels to the CPU (hundreds of MB at 8K, so off the main thread), releases
        /// the GPU texture immediately, and wraps the copy as a `CGImage`.
        func takeImage() -> CGImage? {
            guard let texture else { return nil }
            defer { self.texture = nil }
            let width = layout.width, height = layout.height, bytesPerPixel = layout.bytesPerPixel
            let bytesPerRow = width * bytesPerPixel
            var data = Data(count: bytesPerRow * height)
            data.withUnsafeMutableBytes { buffer in
                texture.getBytes(buffer.baseAddress!, bytesPerRow: bytesPerRow,
                                 from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
            }
            guard let provider = CGDataProvider(data: data as CFData),
                  let space = CGColorSpace(name: layout.colourSpace),
                  let image = CGImage(width: width, height: height, bitsPerComponent: layout.bitsPerComponent,
                                      bitsPerPixel: bytesPerPixel * 8, bytesPerRow: bytesPerRow, space: space,
                                      bitmapInfo: CGBitmapInfo(rawValue: layout.bitmapInfo), provider: provider,
                                      decode: nil, shouldInterpolate: false, intent: .defaultIntent)
            else { return nil }
            return layout.headroom > 1 ? CGImageCreateCopyWithContentHeadroom(layout.headroom, image) : image
        }
    }

    nonisolated enum WriteError: LocalizedError {
        case couldNotEncode
        var errorDescription: String? { "The image couldn't be encoded." }
    }

    /// Presents `accumulation` (`samples` samples of `scene`) for `format` and writes it to
    /// `url`. The GPU part is encoded here; reading back, compressing and writing run in the
    /// background (a 4K video frame's readback alone held up the window by 10–25 ms).
    static func write(_ accumulation: MTLTexture, samples: Int, scene: SceneModel,
                      format: FinalRenderSettings.Format, to url: URL, renderer: Renderer) async throws {
        let pictures = try await present(accumulation, samples: samples, post: scene.post, format: format,
                                         renderer: renderer)
        try await encode(pictures, scene: scene, format: format, to: url)
    }

    /// The present pass for `format`, finished on the GPU: one picture, or two for HDR (the
    /// ordinary one first).
    static func present(_ accumulation: MTLTexture, samples: Int, post: Post,
                        format: FinalRenderSettings.Format, renderer: Renderer) async throws -> [Picture] {
        let little16 = CGBitmapInfo.byteOrder16Little.rawValue
        let float16 = little16 | CGBitmapInfo.floatComponents.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        func layout(_ bits: Int, _ bytes: Int, _ info: UInt32, _ space: CFString) -> Layout {
            Layout(width: accumulation.width, height: accumulation.height,
                   bitsPerComponent: bits, bytesPerPixel: bytes, bitmapInfo: info, colourSpace: space)
        }
        let picture16 = (MTLPixelFormat.rgba16Unorm, PresentOutput.encoded, Float(1),
                         layout(16, 8, little16 | CGImageAlphaInfo.noneSkipLast.rawValue, CGColorSpace.sRGB))
        var hdr = layout(16, 8, float16, CGColorSpace.extendedLinearSRGB)
        hdr.headroom = hdrHeadroom
        // (pixel format, present mode, headroom, how CoreGraphics reads it)
        let passes: [(MTLPixelFormat, PresentOutput, Float, Layout)] = switch format {
        case .png:
            [(Renderer.pixelFormat, .picture, 1,
              layout(8, 4, CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue,
                     CGColorSpace.sRGB))]
        case .png16: [picture16]
        case .hdr: [picture16, (.rgba16Float, .picture, hdrHeadroom, hdr)]
        case .exr: [(.rgba16Float, .sceneLight, 1, layout(16, 8, float16, CGColorSpace.extendedLinearSRGB))]
        }

        guard let commandBuffer = renderer.commandQueue.makeCommandBuffer() else { throw WriteError.couldNotEncode }
        var outputs: [MTLTexture] = []
        for (pixelFormat, mode, headroom, _) in passes {
            // Shared: Apple Silicon shares memory, so the CPU reads it directly.
            guard let output = renderer.device.makeTexture2D(pixelFormat, width: accumulation.width, height: accumulation.height,
                                                             usage: [.shaderWrite], storageMode: .shared)
            else { throw WriteError.couldNotEncode }
            renderer.encodePresent(from: accumulation, sampleCount: samples, into: output, on: commandBuffer,
                                   debugView: .shaded, post: post, headroom: headroom, mode: mode)
            outputs.append(output)
        }
        let failed: Bool = await withCheckedContinuation { continuation in
            commandBuffer.addCompletedHandler { @Sendable buffer in continuation.resume(returning: buffer.status == .error) }
            commandBuffer.commit()
        }
        if failed { throw WriteError.couldNotEncode }
        return zip(passes, outputs).map { pass, texture in Picture(texture: texture, layout: pass.3) }
    }

    /// Reads back, compresses and writes. Slow for big pictures (seconds at 8K), so it runs off
    /// the main thread.
    @concurrent
    nonisolated static func encode(_ pictures: [Picture], scene: SceneModel,
                                   format: FinalRenderSettings.Format, to url: URL) async throws {
        let images = pictures.compactMap { $0.takeImage() }
        guard images.count == pictures.count,
              let destination = CGImageDestinationCreateWithURL(url as CFURL, format.contentType.identifier as CFString, 1, nil)
        else { throw WriteError.couldNotEncode }
        let metadata = try SceneFile.imageMetadata(for: scene)
        switch format {
        case .png, .png16:
            CGImageDestinationAddImageAndMetadata(destination, images[0], metadata, nil)
        case .hdr:
            // Our ordinary picture is the base; ImageIO works out the gain map from it and the
            // HDR picture (macOS 26).
            CGImageDestinationAddImageAndMetadata(destination, images[0], metadata, [
                // HEIC is lossy; at the default quality fine noise and fringes shifted by up to
                // 33 of 255 (measured). The file is for keeping, so near lossless.
                kCGImageDestinationLossyCompressionQuality: Self.hdrQuality,
                kCGImageDestinationEncodeRequest: kCGImageDestinationEncodeToISOGainmap,
                kCGImageDestinationEncodeRequestOptions: [kCGImageDestinationEncodeIsBaseImage: true],
            ] as CFDictionary)
            CGImageDestinationAddImage(destination, images[1], [
                kCGImageDestinationLossyCompressionQuality: Self.hdrQuality,
                kCGImageDestinationEncodeRequest: kCGImageDestinationEncodeToISOGainmap,
                kCGImageDestinationEncodeRequestOptions: [kCGImageDestinationEncodeGenerateGainMapWithBaseImage: true],
            ] as CFDictionary)
        case .exr:
            CGImageDestinationAddImage(destination, images[0], nil)
        }
        guard CGImageDestinationFinalize(destination) else { throw WriteError.couldNotEncode }
        if !format.carriesScene {
            try SceneFile.data(for: scene).write(to: sceneFileURL(besideImageAt: url), options: .atomic)
        }
    }

    /// Where an OpenEXR's scene goes: "Shape.exr" → "Shape.exr.json". Not "Shape.json": that
    /// may be the user's own scene file, which this would overwrite without asking.
    nonisolated static func sceneFileURL(besideImageAt url: URL) -> URL {
        url.appendingPathExtension("json")
    }
}
