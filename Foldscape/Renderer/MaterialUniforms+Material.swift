import Foundation
import simd

extension MaterialUniforms {
    /// The scene's material with each plane's color, emission and finish where the shader looks for
    /// it: at the plane's place in the list (`FoldPlane.colourSlot`).
    nonisolated init(_ scene: SceneModel) {
        self.init(scene.material.withPlaneLists(orderedFor: scene.fractal.planes))
    }

    /// The GPU's float copy of the material (gradient colours in Oklab), with the friendly settings turned into
    /// what the shader uses: fold detail into a weight ratio between iterations, the slope
    /// angle into the two normal heights of its fade, Glitter smoothing into a spread.
    nonisolated init(_ material: Material) {
        self.init()
        dark = simd_float3(material.dark)
        light = simd_float3(material.light)
        top = simd_float3(material.top)
        withUnsafeMutableBytes(of: &palette) { slots in
            let colours = slots.bindMemory(to: simd_float3.self)
            for (index, colour) in material.planeColours.prefix(colours.count).enumerated() {
                colours[index] = simd_float3(colour)
            }
        }
        foldAmount = Float(material.foldAmount)
        // Detail 0…1 → ratio ½…2: early folds count most, all alike at ½, late ones most.
        foldFalloff = Float(pow(2, 2 * material.foldDetail - 1))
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
        gradientAmount = Float(material.gradientAmount)
        roughness = Float(material.roughness)
        metal = Float(material.metal)
        // Squared so the slider's low end is fine: its middle is strength 1, its top 4.
        glitterSpread = Float(4 * material.glitterSmoothing * material.glitterSmoothing)
        coat = Float(material.coat)
        coatRoughness = Float(material.coatRoughness)
        finishPerColour = material.finishPerColour ? 1 : 0
        let finish = { (f: Finish) in simd_float2(Float(f.roughness), Float(f.metal)) }
        withUnsafeMutableBytes(of: &paletteFinish) { slots in
            let finishes = slots.bindMemory(to: simd_float2.self)
            for (index, f) in material.planeFinishes.prefix(finishes.count).enumerated() { finishes[index] = finish(f) }
        }
        withUnsafeMutableBytes(of: &gradientFinish) { slots in
            let finishes = slots.bindMemory(to: simd_float2.self)
            for (index, f) in material.gradientFinishes.prefix(finishes.count).enumerated() { finishes[index] = finish(f) }
        }
        topFinish = finish(material.topFinish)
        hasEmission = material.hasActiveEmission ? 1 : 0
        withUnsafeMutableBytes(of: &paletteEmission) { slots in
            let emissions = slots.bindMemory(to: Float.self)
            for (index, e) in material.planeEmissions.prefix(emissions.count).enumerated() { emissions[index] = Float(e) }
        }
        withUnsafeMutableBytes(of: &gradientEmission) { slots in
            let emissions = slots.bindMemory(to: Float.self)
            for (index, e) in material.gradientEmissions.prefix(emissions.count).enumerated() { emissions[index] = Float(e) }
        }
        foldBlend = Float(material.foldBlend)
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
        hasMaterialDrivers = material.hasMaterialDrivers ? 1 : 0
        roughnessDriver = MaterialDriverUniforms(material.roughnessDriver)
        metalDriver = MaterialDriverUniforms(material.metalDriver)
        coatDriver = MaterialDriverUniforms(material.coatDriver)
        emissionDriver = MaterialDriverUniforms(material.emissionDriver)
    }
}

extension MaterialDriverUniforms {
    nonisolated init(_ driver: MaterialDriver) {
        self.init()
        enabled = driver.isEnabled ? 1 : 0
        source = GradientDriver(driver.source ?? .orbit)
        rangeMin = Float(driver.rangeMin)
        rangeMax = Float(driver.rangeMax)
        low = Float(driver.low)
        high = Float(driver.high)
        amount = Float(driver.amount)
    }
}

extension GradientDriver {
    nonisolated init(_ source: Material.GradientSource) {
        switch source {
        case .orbit: self = .orbit
        case .cavity: self = .cavity
        case .crease: self = .crease
        case .curvature: self = .curvature
        case .rim: self = .rim
        case .strata: self = .strata
        case .radial: self = .radial
        case .planeTrap: self = .planeTrap
        case .iteration: self = .iteration
        case .veining: self = .veining
        }
    }
}
