import Foundation
import simd

extension FractalUniforms {
    /// The GPU's float copy of the fractal settings, angles turned into (cos, sin) pairs.
    /// The iteration count isn't here: it's a function constant, chosen with the pipeline.
    init(_ fractal: Fractal) {
        self.init(
            centre: simd_float3(fractal.centre),
            scale: Float(fractal.scale),
            rotationAboutZ: Self.cosSin(degrees: fractal.rotationAboutZ),
            rotationAboutX: Self.cosSin(degrees: fractal.rotationAboutX)
        )
    }

    private static func cosSin(degrees: Double) -> simd_float2 {
        let radians = degrees * .pi / 180
        return simd_float2(Float(cos(radians)), Float(sin(radians)))
    }
}
