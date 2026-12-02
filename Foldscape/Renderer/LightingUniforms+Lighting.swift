import Foundation
import simd

extension LightingUniforms {
    /// The GPU's float copy of the light: angles turned into directions and cones, brightness
    /// folded into the colours. The camera's turn places lights that follow it; its position and
    /// orbit distance place a headlight (step 23a). The ground and the fog travel with the light
    /// (shadow rays test the ground too): the ground stands under the placement, and the fog is
    /// thickest at the ground's height.
    nonisolated init(_ scene: SceneModel) {
        self.init()
        let lighting = scene.lighting, camera = scene.camera
        sunDirection = simd_float3(lighting.sunDirection(cameraYaw: camera.yaw))
        sunLight = simd_float3(lighting.sunColour * lighting.sunBrightness)
        skyHorizon = simd_float3(lighting.skyHorizon * lighting.skyBrightness)
        skyZenith = simd_float3(lighting.skyZenith * lighting.skyBrightness)
        sunCosRadius = Float(cos((lighting.sunSize / 2).radians))
        bounces = UInt32(clamping: lighting.bounces)
        haloStrength = Float(0.08 * lighting.haloStrength)
        haloPower = Float(lighting.haloPower)
        let used = lighting.lights.prefix(Int(MaxExtraLights))
        lightCount = UInt32(used.count)
        withUnsafeMutableBytes(of: &lights) { slots in
            let slots = slots.bindMemory(to: ExtraLightUniforms.self)
            for (index, light) in used.enumerated() {
                slots[index] = ExtraLightUniforms(light, camera: camera)
            }
        }
        ground = GroundUniforms(scene.ground, placement: scene.placement)
        fog = FogUniforms(lighting.fog, groundHeight: scene.ground.height)
    }
}

extension FogUniforms {
    /// The fog thickest at the ground's height, which it keeps while the ground is hidden.
    nonisolated init(_ fog: Fog, groundHeight: Double) {
        self.init(density: Float(fog.density), falloff: Float(fog.hug), height: Float(groundHeight))
    }
}

extension ExtraLightUniforms {
    nonisolated init(_ light: Light, camera: OrbitCamera) {
        switch light.kind {
        case .directional:
            self.init(direction: simd_float3(light.direction(cameraYaw: camera.yaw)),
                      light: simd_float3(light.colour * light.brightness),
                      cosRadius: Float(cos((light.size / 2).radians)),
                      referenceDistance: 0, kind: .directional)
        case .headlight:
            self.init(direction: simd_float3(camera.position),
                      light: simd_float3(light.colour * light.brightness),
                      cosRadius: 1, referenceDistance: Float(camera.distance), kind: .headlight)
        }
    }
}
