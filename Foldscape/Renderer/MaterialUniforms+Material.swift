import Foundation
import simd

nonisolated extension MaterialUniforms {
    /// The scene's material as GPU uniforms.
    nonisolated init(_ scene: SceneModel) {
        self.init(scene.material)
    }

    /// The GPU's float copy of the material (gradient colours in Oklab), with the friendly settings turned into
    /// what the shader uses: the slope angle into the two normal heights of its fade, Glitter smoothing into a spread.
    nonisolated init(_ material: Material) {
        self.init()
        let material = material.clamped()
        top = simd_float3(material.top)
        // The fade runs from the slope angle up to 0.3 of it (60° → 18°: the reference's
        // smoothstep from 0.5 to 0.95).
        let angle = material.slopeAngle.radians
        slopeStart = Float(cos(angle))
        slopeFull = Float(cos(0.3 * angle))
        slopeAmount = Float(material.slopeAmount)
        // Converted here once, not per pixel: the shader blends the gradient in Oklab.
        withUnsafeMutableBytes(of: &gradient) { slots in
            let colours = slots.bindMemory(to: simd_float3.self)
            for (index, colour) in material.gradientColours.prefix(colours.count).enumerated() {
                colours[index] = simd_float3(Oklab.fromLinear(colour))
            }
        }
        gradientCount = Int32(material.gradientCount)
        gradientRepeat = Float(material.gradientRepeat)
        gradientOffset = Float(material.gradientOffset)
        roughness = Float(material.roughness)
        metal = Float(material.metal)
        // Squared so the slider's low end is fine: its middle is strength 1, its top 4.
        glitterSpread = Float(4 * material.glitterSmoothing * material.glitterSmoothing)
        coat = Float(material.coat)
        coatRoughness = Float(material.coatRoughness)
        hasEmission = material.hasActiveEmission ? 1 : 0
        withUnsafeMutableBytes(of: &gradientEmission) { slots in
            let emissions = slots.bindMemory(to: Float.self)
            for (index, e) in material.gradientEmissions.prefix(emissions.count).enumerated() { emissions[index] = Float(e) }
        }
        gradientSourceA = GradientDriver(material.gradientSource)
        if let morph = material.gradientSourceMorph {
            gradientSourceB = GradientDriver(morph.source)
            gradientSourceMix = Float(morph.amount.clamped(to: Material.amountRange))
        } else {
            gradientSourceB = gradientSourceA
            gradientSourceMix = 0
        }
        gradientClamp = material.gradientClamp ? 1 : 0
        gradientMin = Float(material.gradientMin)
        gradientMax = Float(material.gradientMax)
        cutFaceColour = simd_float3(material.cutFace.colour)
        emissionDriverColour = simd_float3(material.emissionDriverColour)
        cutFaceEnabled = material.cutFace.isEnabled ? 1 : 0
        cutFaceAmount = Float(material.cutFace.amount)
        cutFaceColourAmount = Float(material.cutFace.colourAmount)
        cutFaceRoughness = Float(material.cutFace.roughness)
        cutFaceMetal = Float(material.cutFace.metal)
        cutFaceCoat = Float(material.cutFace.coat)
        cutFaceEmission = Float(material.cutFace.emission)
        hasMaterialDrivers = material.hasMaterialDrivers || material.mask.isEnabled ? 1 : 0
        roughnessDriver = MaterialDriverUniforms(material.roughnessDriver)
        metalDriver = MaterialDriverUniforms(material.metalDriver)
        coatDriver = MaterialDriverUniforms(material.coatDriver)
        emissionDriver = MaterialDriverUniforms(material.emissionDriver)
        sheenColour = simd_float3(material.sheenColour)
        translucencyColour = simd_float3(material.translucencyColour)
        bump = Float(material.bump)
        bumpSize = Float(material.bumpSize.clamped(to: Material.bumpSizeRange))
        bumpPattern = BumpPattern(material.bumpPattern)
        sheen = Float(material.sheen)
        sheenRoughness = Float(material.sheenRoughness)
        translucency = Float(material.translucency)
        translucencyDepth = Float(material.translucencyDepth.clamped(to: Material.translucencyDepthRange))
        transmission = Float(material.transmission)
        subsurfaceColour = simd_float3(material.subsurfaceColour)
        ior = Float(material.ior.clamped(to: Material.iorRange))
        absorptionDepth = Float(material.absorptionDepth.clamped(to: Material.absorptionDepthRange))
        subsurface = Float(material.subsurface)
        subsurfaceDepth = Float(material.subsurfaceDepth.clamped(to: Material.subsurfaceDepthRange))
        subsurfaceAnisotropy = Float(material.subsurfaceAnisotropy.clamped(to: Material.subsurfaceAnisotropyRange))
        withUnsafeMutableBytes(of: &gradientPosition) { slots in
            let positions = slots.bindMemory(to: Float.self)
            for (index, pos) in material.gradientPositions.prefix(positions.count).enumerated() {
                positions[index] = Float(pos)
            }
        }
        withUnsafeMutableBytes(of: &gradientMidpoint) { slots in
            let midpoints = slots.bindMemory(to: Float.self)
            for (index, mid) in material.gradientMidpoints.prefix(midpoints.count).enumerated() {
                midpoints[index] = Float(mid)
            }
        }
        gradientCurve = GradientCurve(material.gradientCurve)
        gradientIsUniform = material.isUniformGradientRamp ? 1 : 0
        let mask = material.mask
        maskEnabled = mask.isEnabled ? 1 : 0
        maskSource = GradientDriver(mask.source ?? .orbit)
        maskTint = simd_float3(mask.tint)
        maskLow = Float(mask.lowEdge)
        maskHigh = Float(mask.highEdge)
        maskFeather = Float(mask.feather)
        maskRoughness = Float(mask.roughness)
        maskMetal = Float(mask.metal)
        maskCoat = Float(mask.coat)
        maskBump = Float(mask.bump)
        maskTintAmount = Float(mask.tintAmount)
        maskSetsBump = material.maskSetsBump ? 1 : 0
    }
}

nonisolated extension MaterialDriverUniforms {
    nonisolated init(_ driver: MaterialDriver) {
        self.init()
        enabled = driver.isEnabled ? 1 : 0
        source = GradientDriver(driver.source ?? .orbit)
        rangeMin = Float(driver.rangeMin)
        rangeMax = Float(driver.rangeMax)
        low = Float(driver.low)
        high = Float(driver.high)
    }
}

nonisolated extension GradientDriver {
    nonisolated init(_ source: Material.GradientSource) {
        switch source {
        case .orbit: self = .orbit
        case .cavity: self = .cavity
        case .crease: self = .crease
        case .curvature: self = .curvature
        case .rim: self = .rim
        case .strata: self = .strata
        case .radial: self = .radial
        case .veining: self = .veining
        }
    }
}

nonisolated extension BumpPattern {
    nonisolated init(_ pattern: Material.BumpPattern) {
        switch pattern {
        case .grain: self = .grain
        case .pores: self = .pores
        case .strata: self = .strata
        case .grooves: self = .grooves
        }
    }
}

nonisolated extension GradientCurve {
    nonisolated init(_ curve: Material.GradientCurve) {
        switch curve {
        case .smooth: self = .smooth
        case .linear: self = .linear
        case .step: self = .step
        }
    }
}
