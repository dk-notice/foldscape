import simd

extension GroundUniforms {
    /// The GPU's copy of the ground. A disc stands centred under the fractal's middle, so it moves
    /// with the placement. Hidden, or fully dissolved, it is off: the shader then skips every test.
    /// Roughness 1 with Metal 0 is the matte mode, whose shader lines are those from before the
    /// shine (step 30b), so a matte ground's pictures keep every bit.
    nonisolated init(_ ground: Ground, placement: Placement) {
        self.init(colour: simd_float3(ground.colour),
                  centre: simd_float2(Float(placement.position.x), Float(placement.position.z)),
                  height: Float(ground.height),
                  radius: ground.shape == .disc ? Float(ground.radius) : 0,
                  mode: !ground.isVisible ? .off : ground.roughness < 1 || ground.metal > 0 ? .shiny : .matte,
                  amount: Float(ground.amount),
                  roughness: Float(ground.roughness),
                  metal: Float(ground.metal))
    }
}
