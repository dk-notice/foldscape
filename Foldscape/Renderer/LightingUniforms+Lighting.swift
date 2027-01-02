import Foundation
import simd

nonisolated extension LightingUniforms {
    /// The GPU's float copy of the light: angles turned into directions and cones, brightness
    /// folded into the colours. The camera's turn places lights that follow it; its position and
    /// orbit distance place a headlight (step 23a). The ground and the fog travel with the light
    /// (shadow rays test the ground too): the ground stands under the placement, and the fog is
    /// thickest at the ground's height.
    nonisolated init(_ scene: SceneModel) {
        self.init()
        let lighting = scene.lighting, camera = scene.camera
        sunDirection = simd_float3(lighting.sunDirection(cameraYaw: camera.yaw))
        // A light switched off is sent at brightness 0, which the shader skips.
        sunLight = simd_float3(lighting.sunColour * lighting.sun.effectiveBrightness)
        // The sky and the glow switched off are sent at brightness 0 too (step 71b-2b).
        skyHorizon = simd_float3(lighting.skyHorizon * lighting.effectiveSkyBrightness)
        skyZenith = simd_float3(lighting.skyZenith * lighting.effectiveSkyBrightness)
        sunCosRadius = Float(cos((lighting.sunSize / 2).radians))
        bounces = UInt32(clamping: lighting.bounces)
        haloStrength = Float(0.08 * lighting.haloStrength)
        haloPower = Float(lighting.haloPower)
        let used = lighting.lights.prefix(Int(MaxExtraLights))
        lightCount = UInt32(used.count)
        withUnsafeMutableBytes(of: &lights) { slots in
            let slots = slots.bindMemory(to: ExtraLightUniforms.self)
            for (index, light) in used.enumerated() {
                slots[index] = ExtraLightUniforms(light, camera: camera, placement: scene.placement)
            }
        }
        ground = GroundUniforms(scene.ground, placement: scene.placement)
        fog = FogUniforms(lighting.fog, groundHeight: scene.ground.height, cameraDistance: camera.distance)
        fogTint = simd_float4(simd_float3(lighting.fog.tintLight), Float(lighting.fog.tintAmount))
        emissiveMultiplier = Float(lighting.effectiveEmissiveMultiplier)
        separateBackground = lighting.separateBackground ? 1 : 0
        backgroundHorizon = simd_float3(lighting.backgroundHorizon * lighting.backgroundBrightness)
        backgroundZenith = simd_float3(lighting.backgroundZenith * lighting.backgroundBrightness)
        skyBelow = simd_float4(simd_float3(lighting.skyBelow * lighting.effectiveSkyBrightness),
                               Float(lighting.skyBelowAmount))
        backgroundRadial = Float(lighting.backgroundRadial)
        // The pool's middle is behind the shape: along the line from the camera through the
        // shape's middle (straight ahead for a camera standing in that middle). Its size is a
        // share of the picture's height, which spans 2 · tan(half the field of view).
        let toShape = scene.placement.position - camera.position
        let distance = simd_length(toShape)
        let middle = distance > 1e-9 ? toShape / distance : camera.forward
        let halfWayTangent = lighting.backgroundRadialSize * 2 * camera.tanHalfFieldOfView
        backgroundPool = simd_float4(simd_float3(middle), Float(1 / halfWayTangent))
    }
}

nonisolated extension FogUniforms {
    /// The fog thickest at the ground's height, which it keeps while the ground is hidden, and
    /// beginning its `start` × the camera's distance along each camera ray. The shader gets
    /// world units whether or not the fog scales with the camera (step 88).
    nonisolated init(_ fog: Fog, groundHeight: Double, cameraDistance: Double) {
        self.init(density: Float(fog.density(cameraDistance: cameraDistance)),
                  falloff: Float(fog.falloff(cameraDistance: cameraDistance)), height: Float(groundHeight),
                  scatter: Float(fog.scatter), anisotropy: Float(fog.anisotropy),
                  start: Float(fog.startDistance(cameraDistance: cameraDistance)))
    }
}

nonisolated extension ExtraLightUniforms {
    nonisolated init(_ light: Light, camera: OrbitCamera, placement: Placement = Placement()) {
        self.init()
        self.light = simd_float3(light.colour * light.effectiveBrightness)
        switch light.kind {
        case .directional:
            kind = .directional
            direction = simd_float3(light.direction(cameraYaw: camera.yaw))
            cosRadius = Float(cos((light.size / 2).radians))
        case .local:
            kind = .local
            // World units here, whichever way the light is held: one that travels with the
            // camera stores multiples of the camera's distance (step 78-1).
            direction = simd_float3(light.localPosition(camera: camera, around: placement.position))
            cosRadius = 1
            referenceDistance = Float(light.worldReferenceDistance(camera: camera))
            falloff = Float(light.falloff)
            bulbRadius = Float(light.worldRadius(camera: camera))
            // Its beam points from the bulb to its aim (step 81-1). A bulb standing on its own
            // aim has no way to point: it shines all round.
            let beamAxis = light.beamAxis(camera: camera, around: placement.position)
            axis = simd_float3(beamAxis ?? SIMD3(0, 0, 1))
            (beamCosOuter, beamCosInner) = Self.beamCones(beamAxis == nil ? Light.allRoundBeam : light.beamWidth,
                                                          edge: light.beamEdge)
        case .headlight:
            kind = .headlight
            // Carried ahead of the camera along its view (0: at the camera). The bulb is as
            // wide as `size` degrees look from the camera, so at the camera it is a point.
            let ahead = light.distanceAhead * camera.distance
            direction = simd_float3(camera.position + ahead * camera.forward)
            axis = simd_float3(camera.forward)
            cosRadius = 1
            referenceDistance = Float(camera.distance)
            falloff = Float(light.falloff)
            bulbRadius = Float(ahead * tan((light.size / 2).radians))
            (beamCosOuter, beamCosInner) = Self.beamCones(light.beamWidth, edge: light.beamEdge)
        }
    }

    /// The cosines of a beam's two cones about its axis, for a headlight or a local light: where
    /// the beam ends and where its fade starts.
    nonisolated static func beamCones(_ width: Double, edge: Double) -> (outer: Float, inner: Float) {
        // Below any cosine, so every direction is inside the beam at full strength, and the
        // shader skips the beam altogether.
        guard width < Light.allRoundBeam else { return (-3, -2) }
        // Past half a turn the soft edge shrinks to nothing at all round, where there is
        // no edge left to soften: without this a wide beam with a soft edge still dimmed
        // what the camera sees, and a blend through 360 jumped.
        let outer = (width / 2).radians
        let edge = edge * min(1, (Light.allRoundBeam - width) / 180)
        return (Float(cos(outer)), Float(cos(outer * (1 - edge))))
    }
}
