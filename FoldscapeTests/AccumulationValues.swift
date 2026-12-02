import Metal

// Reading back what `Renderer.renderAccumulation` returns: a CPU-readable `rgba32Float` texture
// holding the sum of every sample (linear light, before tone mapping), or for a debug view its
// value. Several suites check these numbers directly.

extension MTLTexture {
    /// Every value, four per pixel (red, green, blue, alpha), rows top to bottom.
    func rgbaFloats() -> [Float] {
        var values = [Float](repeating: 0, count: width * height * 4)
        getBytes(&values, bytesPerRow: width * 4 * MemoryLayout<Float>.stride,
                 from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return values
    }

    /// The average brightness (mean of red, green, blue) of every pixel, for an accumulation of
    /// `samples` samples.
    func averageBrightness(samples: Int) -> [Float] {
        let sums = rgbaFloats()
        return (0..<width * height).map { pixel in
            (sums[4 * pixel] + sums[4 * pixel + 1] + sums[4 * pixel + 2]) / Float(3 * samples)
        }
    }
}
