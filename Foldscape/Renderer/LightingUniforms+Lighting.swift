import Foundation
import simd

extension LightingUniforms {
    /// The GPU's float copy of the light: angles turned into a direction and a cone,
    /// brightness folded into the colours. The camera's turn places a sun that follows it.
    nonisolated init(_ lighting: Lighting, cameraYaw: Double) {
        self.init(
            sunDirection: simd_float3(lighting.sunDirection(cameraYaw: cameraYaw)),
            sunLight: simd_float3(lighting.sunColour * lighting.sunBrightness),
            skyHorizon: simd_float3(lighting.skyHorizon * lighting.skyBrightness),
            skyZenith: simd_float3(lighting.skyZenith * lighting.skyBrightness),
            sunCosRadius: Float(cos((lighting.sunSize / 2).radians)),
            bounces: UInt32(clamping: lighting.bounces))
    }
}
