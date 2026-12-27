import Metal
import simd

/// The gradient driver image (step 70b-2): for each pixel of an accumulation image, the raw value
/// of the gradient's driver where the camera ray first met the fractal, and the share of the
/// colour there that is the gradient's own (`surfaceColour()` in PathTracer.h works both out). The window's first
/// sample of a picture writes it; the gradient ramp's histogram and eyedropper read it here on
/// the CPU, and the present pass reads it for the band highlight.
///
/// Beside those two (step 70e-2), for the Material Mask's band bar: the raw value of the mask's
/// pattern there, and 1 where the first hit is the fractal, the only place the mask reads.
///
/// Raw values, not ramp positions, so a reader with a mapping of its own (the mask's band) can
/// use the same image. 32-bit floats: at Repeat 10 a half float's steps would show as stairs on
/// a thin band. Shared with the CPU, so a read is a copy of a few rows or pixels with no GPU work.
struct DriverImage {
    static let pixelFormat = MTLPixelFormat.rgba32Float
    /// One pixel: (gradient driver, the gradient's share, mask pattern value, 1 on the fractal).
    typealias Pixel = SIMD4<Float>
    /// The gradient's share of the colour below which a pixel counts as not coloured by it.
    static let leastShare: Float = 0.5

    let texture: MTLTexture

    init?(device: MTLDevice, width: Int, height: Int) {
        guard let texture = device.makeTexture2D(Self.pixelFormat, width: max(width, 1), height: max(height, 1),
                                                 usage: [.shaderRead, .shaderWrite], storageMode: .shared)
        else { return nil }
        self.texture = texture
    }

    /// Pixels at points spread evenly over the image: at most `rows` rows of at most
    /// `columns` each. Enough for a histogram, at a small fraction of the image's bytes.
    func spreadSamples(rows: Int = 96, columns: Int = 256) -> [Pixel] {
        let width = texture.width, height = texture.height
        let rowCount = min(rows, height), columnCount = min(columns, width)
        var row = [Pixel](repeating: .zero, count: width)
        var samples: [Pixel] = []
        samples.reserveCapacity(rowCount * columnCount)
        for r in 0..<rowCount {
            let y = (2 * r + 1) * height / (2 * rowCount)
            row.withUnsafeMutableBytes { bytes in
                texture.getBytes(bytes.baseAddress!, bytesPerRow: width * MemoryLayout<Pixel>.stride,
                                 from: MTLRegionMake2D(0, y, width, 1), mipmapLevel: 0)
            }
            for c in 0..<columnCount {
                samples.append(row[(2 * c + 1) * width / (2 * columnCount)])
            }
        }
        return samples
    }

    /// The driver's value at an image point (0…1 across and down), from the nearest pixel within
    /// two that the gradient colours: a lacy shape has gaps a pointer rarely rests exactly beside
    /// (the surface probe looks around the same way). Nil on the sky, the ground, or a tinted patch.
    func value(atX x: Double, y: Double) -> Float? {
        nearest(toX: x, y: y) { $0.y >= Self.leastShare && $0.y <= 1 && $0.x.isFinite ? $0.x : nil }
    }

    /// The mask pattern's value at an image point, looked for around it in the same way. Nil
    /// off the fractal (the sky, the ground): the mask reads nowhere else.
    func maskValue(atX x: Double, y: Double) -> Float? {
        nearest(toX: x, y: y) { $0.w == 1 && $0.z.isFinite ? $0.z : nil }
    }

    /// What `read` makes of the pixel at an image point, or of the nearest within two of it
    /// that it makes anything of.
    private func nearest(toX x: Double, y: Double, _ read: (Pixel) -> Float?) -> Float? {
        let width = texture.width, height = texture.height
        let cx = min(max(Int(x * Double(width)), 0), width - 1)
        let cy = min(max(Int(y * Double(height)), 0), height - 1)
        let x0 = max(cx - 2, 0), y0 = max(cy - 2, 0)
        let w = min(cx + 2, width - 1) - x0 + 1, h = min(cy + 2, height - 1) - y0 + 1
        var pixels = [Pixel](repeating: .zero, count: w * h)
        pixels.withUnsafeMutableBytes { bytes in
            texture.getBytes(bytes.baseAddress!, bytesPerRow: w * MemoryLayout<Pixel>.stride,
                             from: MTLRegionMake2D(x0, y0, w, h), mipmapLevel: 0)
        }
        var best: (distance: Int, value: Float)?
        for py in 0..<h {
            for px in 0..<w {
                guard let value = read(pixels[py * w + px]) else { continue }
                let dx = x0 + px - cx, dy = y0 + py - cy
                let distance = dx * dx + dy * dy
                if best == nil || distance < best!.distance { best = (distance, value) }
            }
        }
        return best?.value
    }
}
