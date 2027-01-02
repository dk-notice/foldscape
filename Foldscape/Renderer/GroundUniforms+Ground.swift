import simd

nonisolated extension GroundUniforms {
    /// The GPU's copy of the ground. A disc stands centred under the fractal's middle, so it moves
    /// with the placement. Hidden, or fully dissolved, it is off: the shader then skips every test.
    /// Roughness 1 with Metal 0 is the matte mode, whose shader lines are those from before the
    /// shine (step 30b), so a matte ground's pictures keep every bit.
    nonisolated init(_ ground: Ground, placement: Placement) {
        // Shiny or matte is decided from the numbers the shader gets, as `hasGloss()` does for
        // the fractal: a roughness a hair under 1 is 1 as a Float, and so matte.
        let roughness = Float(ground.roughness), metal = Float(ground.metal)
        let pattern: GroundRipple = switch ground.ripplePattern {
        case .waves: .waves
        case .rings: .rings
        case .choppy: .choppy
        }
        self.init(colour: simd_float3(ground.colour),
                  centre: simd_float2(Float(placement.position.x), Float(placement.position.z)),
                  height: Float(ground.height),
                  radius: ground.shape == .disc ? Float(ground.radius) : 0,
                  mode: !ground.isVisible ? .off : roughness < 1 || metal > 0 ? .shiny : .matte,
                  amount: Float(ground.amount),
                  roughness: roughness,
                  metal: metal,
                  ripples: Float(ground.ripples),
                  // The shader divides by it: never 0, even from a scene that wasn't clamped.
                  rippleSize: Float(ground.rippleSize.clamped(to: Ground.rippleSizeRange)),
                  ripplePattern: pattern,
                  rippleAngle: Float(ground.rippleAngle.radians),
                  ripplePhase: Float(ground.ripplePhase),
                  edgeFade: Float(ground.edgeFade))
    }
}
