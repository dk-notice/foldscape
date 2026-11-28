import Foundation
import simd

extension LightingUniforms {
    /// The GPU's float copy of the light: angles turned into a direction and a cone,
    /// brightness folded into the colours.
    nonisolated init(_ lighting: Lighting) {
        self.init(
            sunDirection: simd_float3(lighting.sunDirection),
            sunLight: simd_float3(lighting.sunColour * lighting.sunBrightness),
            skyHorizon: simd_float3(lighting.skyHorizon * lighting.skyBrightness),
            skyZenith: simd_float3(lighting.skyZenith * lighting.skyBrightness),
            sunCosRadius: Float(cos(lighting.sunSize / 2 * .pi / 180)),
            bounces: UInt32(clamping: lighting.bounces))
    }
}

extension MaterialUniforms {
    nonisolated init(_ material: Material) {
        self.init(dark: simd_float3(material.dark), light: simd_float3(material.light),
                  top: simd_float3(material.top))
    }
}
