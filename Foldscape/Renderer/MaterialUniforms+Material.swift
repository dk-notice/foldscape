import Foundation
import simd

extension MaterialUniforms {
    /// Temporary (step 32): the coat sheet renders with and without the darkening under a coat.
    nonisolated(unsafe) static var coatDarkeningForSheets = 1.0

    /// The GPU's float copy of the material (gradient colours in Oklab), with the two friendly settings turned into
    /// what the shader uses: fold detail into a weight ratio between iterations, the slope
    /// angle into the two normal heights of its fade.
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
        coatDarkening = Float(MaterialUniforms.coatDarkeningForSheets)
    }
}
