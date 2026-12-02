import simd

extension GroundUniforms {
    /// The GPU's copy of the ground. A disc stands centred under the fractal's middle, so it moves
    /// with the placement. Hidden, or fully dissolved, it is off: the shader then skips every test.
    nonisolated init(_ ground: Ground, placement: Placement) {
        self.init(colour: simd_float3(ground.colour),
                  centre: simd_float2(Float(placement.position.x), Float(placement.position.z)),
                  height: Float(ground.height),
                  radius: ground.shape == .disc ? Float(ground.radius) : 0,
                  mode: ground.isVisible ? .matte : .off,
                  amount: Float(ground.amount))
    }
}
