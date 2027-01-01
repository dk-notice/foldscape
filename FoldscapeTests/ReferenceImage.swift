import CoreGraphics
import Foundation
import ImageIO
import Metal
import UniformTypeIdentifiers

/// An 8-bit BGRA image in plain memory, as the renderer's offscreen texture holds it.
/// Reads and writes PNGs, and compares two images within a tolerance.
nonisolated struct PixelImage {
    let width: Int
    let height: Int
    var bytes: [UInt8]  // B, G, R, A per pixel, rows top to bottom

    /// Copies a texture in `Renderer.pixelFormat` back to the CPU.
    init(texture: MTLTexture) {
        width = texture.width
        height = texture.height
        bytes = [UInt8](repeating: 0, count: width * height * 4)
        texture.getBytes(&bytes, bytesPerRow: width * 4,
                         from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
    }

    init(width: Int, height: Int, bytes: [UInt8]) {
        self.width = width
        self.height = height
        self.bytes = bytes
    }

    /// nil if the file doesn't exist or isn't an image.
    init?(contentsOf url: URL) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        self.init(image: image)
    }

    /// The image converted to sRGB (colour-managed from whatever its colour space is).
    init?(image: CGImage) {
        width = image.width
        height = image.height
        bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = Self.context(buffer.baseAddress, width, height) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        if !drawn { return nil }
    }

    func writePNG(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        var copy = bytes
        let image = copy.withUnsafeMutableBytes { buffer in
            Self.context(buffer.baseAddress, width, height)?.makeImage()
        }
        guard let image,
              let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    }

    /// A bitmap context whose memory layout is BGRA bytes (little-endian ARGB words), tagged
    /// sRGB, the same as the renderer's texture, so pixels go in and out unchanged.
    private static func context(_ memory: UnsafeMutableRawPointer?, _ width: Int, _ height: Int) -> CGContext? {
        CGContext(data: memory, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)
    }
}

/// How two images differ, pixel by pixel. A pixel's difference is its largest channel
/// difference, 0…255.
nonisolated struct ImageComparison {
    let meanDifference: Double
    /// Share of pixels differing by more than `ImageComparison.noticeable`.
    let noticeableShare: Double
    /// Each pixel's difference, amplified 8× so small ones show, as a grey image.
    let differenceImage: PixelImage

    /// A difference of 8 out of 255 is about the smallest step the eye notices in a mid-tone.
    static let noticeable = 8

    /// The tolerance: rounding and GPU-compiler changes shift a few pixels slightly; a real
    /// change in the shape or lighting moves many pixels or moves them a lot.
    var isWithinTolerance: Bool { meanDifference <= 0.25 && noticeableShare <= 0.001 }

    init(_ actual: PixelImage, _ expected: PixelImage) {
        precondition(actual.width == expected.width && actual.height == expected.height)
        let pixelCount = actual.width * actual.height
        var total = 0
        var noticeableCount = 0
        var difference = [UInt8](repeating: 255, count: pixelCount * 4)
        for pixel in 0..<pixelCount {
            var largest = 0
            for channel in 0..<3 {
                let i = pixel * 4 + channel
                largest = max(largest, abs(Int(actual.bytes[i]) - Int(expected.bytes[i])))
            }
            total += largest
            if largest > Self.noticeable { noticeableCount += 1 }
            let grey = UInt8(min(255, largest * 8))
            difference[pixel * 4] = grey
            difference[pixel * 4 + 1] = grey
            difference[pixel * 4 + 2] = grey
        }
        meanDifference = Double(total) / Double(pixelCount)
        noticeableShare = Double(noticeableCount) / Double(pixelCount)
        differenceImage = PixelImage(width: actual.width, height: actual.height, bytes: difference)
    }
}
