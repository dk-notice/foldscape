import Foundation
import Testing
import simd
@testable import Foldscape

/// Step 78-1: a local light that travels with the camera (`Light.travelsWithCamera`). It orbits
/// the camera's target, follows its turn and tilt, and counts its Distance, Radius and
/// reference distance in camera distances; the reference distance is saved with every local
/// light. Switching how a light is held never moves it.
@MainActor
struct TravellingLightTests {
    /// A camera that looks off the shape's middle, turned and tilted, so that every part of
    /// the conversion counts.
    static let camera = OrbitCamera(target: [0.5, -0.2, 0.3], distance: 4.5, yaw: 35, pitch: 20)
    static let centre = SIMD3<Double>(1.0, -0.5, 0.25)

    static func light(_ placement: Light.Placement) -> Light {
        var light = Light(kind: .local, azimuth: 40, elevation: 25, falloff: 1,
                          localDistance: 3, localRadius: 0.3, referenceDistance: 1.5)
        light.followsCamera = placement == .turns
        light.travelsWithCamera = placement == .travels
        return light
    }

    // MARK: Model

    @Test(.tags(.model)) func switchingHowALightIsHeldLeavesItWhereItIs() {
        for from in Light.Placement.allCases {
            let before = Self.light(from)
            #expect(before.placement == from)
            for to in Light.Placement.allCases {
                let after = before.held(to, camera: Self.camera, around: Self.centre)
                #expect(after.placement == to)
                let moved = simd_distance(after.localPosition(camera: Self.camera, around: Self.centre),
                                          before.localPosition(camera: Self.camera, around: Self.centre))
                #expect(moved < 1e-9, "\(from) → \(to) moved the light by \(moved)")
                #expect(abs(after.worldRadius(camera: Self.camera) - before.worldRadius(camera: Self.camera)) < 1e-12)
                #expect(abs(after.worldReferenceDistance(camera: Self.camera)
                            - before.worldReferenceDistance(camera: Self.camera)) < 1e-12)
                // What the light is stays: only where it is held changes.
                #expect(after.brightness == before.brightness && after.falloff == before.falloff)
            }
        }
        // Held the way it already is, nothing changes but rounding.
        let same = Self.light(.travels).held(.travels, camera: Self.camera, around: Self.centre)
        #expect(abs(same.azimuth - 40) < 1e-9 && abs(same.elevation - 25) < 1e-9 && abs(same.localDistance - 3) < 1e-9)
    }

    /// A big shape seen from far off (Megastructure's camera is 48 units out): a bulb three
    /// camera distances away is 144 units from the target, with a 14-unit bulb. Made fixed, it
    /// must not be pulled in to the end of a typed range.
    @Test(.tags(.model)) func aFarBulbOnABigShapeStaysPutWhenMadeFixed() {
        var camera = Self.camera
        camera.distance = 48
        let travelling = Self.light(.travels)
        for to in [Light.Placement.fixed, .turns] {
            let held = travelling.held(to, camera: camera, around: Self.centre)
            #expect(simd_distance(held.localPosition(camera: camera, around: Self.centre),
                                  travelling.localPosition(camera: camera, around: Self.centre)) < 1e-9)
            #expect(abs(held.localRadius - 0.3 * 48) < 1e-9 && abs(held.referenceDistance - 1.5 * 48) < 1e-9)
            #expect(held == held.clamped(), "the converted numbers are inside their ranges")
        }
    }

    /// Where a light is in the camera's own terms, in camera distances from the target.
    static func placeInFrame(_ light: Light, _ camera: OrbitCamera) -> SIMD3<Double> {
        let offset = light.localPosition(camera: camera, around: centre) - camera.target
        return SIMD3((offset * camera.right).sum(), (offset * camera.up).sum(), -(offset * camera.forward).sum())
            / camera.distance
    }

    @Test(.tags(.model)) func aTravellingLightKeepsItsPlaceSizeAndFalloffInTheFrame() {
        let light = Self.light(.travels)
        let home = Self.placeInFrame(light, Self.camera)
        #expect(abs(simd_length(home) - 3) < 1e-12, "Distance 3 is three camera distances from the target")

        var orbited = Self.camera, tilted = Self.camera, panned = Self.camera, zoomed = Self.camera
        orbited.orbit(yawBy: 70, pitchBy: 0)
        tilted.orbit(yawBy: 0, pitchBy: -50)
        panned.pan(rightFraction: 0.4, upFraction: -0.3)
        zoomed.dolly(by: 0.01)
        #expect(panned.target != Self.camera.target && zoomed.distance < 0.1)
        for (name, camera) in [("orbit", orbited), ("tilt", tilted), ("pan", panned), ("zoom", zoomed)] {
            #expect(simd_distance(Self.placeInFrame(light, camera), home) < 1e-9, "\(name) moved it in the frame")
            #expect(abs(light.worldRadius(camera: camera) / camera.distance - 0.3) < 1e-12, "\(name)")
            #expect(abs(light.worldReferenceDistance(camera: camera) / camera.distance - 1.5) < 1e-12, "\(name)")
            #expect(simd_distance(light.inView(of: camera), light.inView(of: Self.camera)) < 1e-12,
                    "\(name) moved its dot on the light ball")
        }
        // A light that only turns follows the turn, and nothing else.
        let turning = Self.light(.turns)
        #expect(simd_distance(Self.placeInFrame(turning, tilted), Self.placeInFrame(turning, Self.camera)) > 0.1)
        #expect(turning.worldRadius(camera: zoomed) == 0.3)
    }

    @Test(.tags(.model)) func theGPUGetsATravellingLightInWorldUnits() {
        let light = Self.light(.travels)
        let sent = ExtraLightUniforms(light, camera: Self.camera, placement: Placement(position: Self.centre))
        #expect(sent.kind == .local)
        let position = light.localPosition(camera: Self.camera, around: Self.centre)
        #expect(simd_distance(sent.direction, simd_float3(position)) < 1e-5)
        #expect(abs(simd_distance(position, Self.camera.target) - 3 * 4.5) < 1e-9)
        #expect(sent.bulbRadius == Float(0.3 * 4.5))
        #expect(sent.referenceDistance == Float(1.5 * 4.5))
        // Azimuth 0, elevation 0 in the camera's frame is the camera's own side of the target.
        var straightOn = light
        (straightOn.azimuth, straightOn.elevation, straightOn.localDistance) = (0, 0, 1)
        #expect(simd_distance(straightOn.localPosition(camera: Self.camera, around: Self.centre),
                              Self.camera.position) < 1e-9)
    }

    @Test(.tags(.model)) func aDragPlacesATravellingLightInTheCamerasFrame() {
        var light = Self.light(.travels)
        let inView = normalize(SIMD3<Double>(0.5, 0.6, -0.4))
        light.setInView(inView, of: Self.camera)
        #expect(simd_distance(light.inView(of: Self.camera), inView) < 1e-12)
        #expect(light.isBehindScene(seenFrom: Self.camera))
        #expect(abs(simd_distance(Self.placeInFrame(light, Self.camera), 3 * inView)) < 1e-9)
        // A swing to the right moves it right in the picture, as for any light.
        var swung = Self.light(.travels)
        swung.swing(right: 20, up: 0, fromBehind: false, inViewOf: Self.camera)
        #expect(swung.inView(of: Self.camera).x > Self.light(.travels).inView(of: Self.camera).x)
        #expect(swung.localDistance == 3)
    }

    // MARK: Files

    @Test(.tags(.model)) func aTravellingLightIsSavedAndAnOlderFilesLightStaysPut() throws {
        var scene = SceneModel()
        scene.lighting.lights = [Self.light(.travels)]
        let reopened = try SceneFile.scene(from: SceneFile.data(for: scene))
        #expect(reopened == scene)
        #expect(reopened.lighting.lights[0].placement == .travels)

        // A file from before step 78-1: fixed or turning as it was, fall-off measured at 2 units.
        let older = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "lights": [{ "kind": "local", "followsCamera": true, "localDistance": 3, "localRadius": 0.3 }] } } }"#
        let old = try SceneFile.scene(from: Data(older.utf8)).lighting.lights[0]
        #expect(old.placement == .turns && !old.travelsWithCamera)
        #expect(old.referenceDistance == Light.localReferenceDistance)
        let sent = ExtraLightUniforms(old, camera: Self.camera, placement: Placement(position: Self.centre))
        #expect(sent.referenceDistance == 2 && sent.bulbRadius == Float(0.3))
        #expect(simd_distance(sent.direction,
                              simd_float3(Self.centre + 3 * old.direction(cameraYaw: Self.camera.yaw))) < 1e-5)

        #expect(Light(kind: .local, referenceDistance: 1e9).clamped().referenceDistance
                == Light.referenceDistanceRange.upperBound)
        #expect(Light(kind: .local, referenceDistance: -1).clamped().referenceDistance
                == Light.referenceDistanceRange.lowerBound)
        // Only a local light travels: the switch left on another kind is not read.
        var directional = Light(kind: .directional, followsCamera: true)
        directional.travelsWithCamera = true
        #expect(directional.placement == .turns)
    }

    // MARK: Blending

    @Test(.tags(.model)) func twoTravellingEndsBlendTheirCameraRelativeNumbers() {
        var a = Self.light(.travels), b = Self.light(.travels)
        (a.azimuth, a.localDistance, a.localRadius, a.referenceDistance) = (10, 1, 0.1, 1)
        (b.azimuth, b.localDistance, b.localRadius, b.referenceDistance) = (50, 3, 0.5, 2)
        // The cameras' turns differ: they must not come into it.
        let mid = Light.blend(a, b, 0.25, cameraYaws: (a: 0, b: 90, mix: 30))
        #expect(mid.placement == .travels)
        #expect(abs(mid.azimuth - 20) < 1e-12 && abs(mid.localDistance - 1.5) < 1e-12)
        #expect(abs(mid.localRadius - 0.2) < 1e-12 && abs(mid.referenceDistance - 1.25) < 1e-12)
    }

    /// Until Step 79 resolves both ends in the world: each half keeps its own end's place, and
    /// what the light is still blends.
    @Test(.tags(.model)) func aTravellingEndAndAFixedEndStepAtHalfway() {
        var a = Self.light(.travels), b = Self.light(.fixed)
        (a.brightness, b.brightness) = (1, 3)
        (b.azimuth, b.localDistance, b.referenceDistance) = (-120, 7, 2)
        let yaws = (a: 0.0, b: 90.0, mix: 30.0)
        let early = Light.blend(a, b, 0.4, cameraYaws: yaws), late = Light.blend(a, b, 0.6, cameraYaws: yaws)
        #expect(early.placement == .travels && early.azimuth == a.azimuth && early.localDistance == a.localDistance
                && early.referenceDistance == a.referenceDistance)
        #expect(late.placement == .fixed && late.azimuth == b.azimuth && late.localDistance == b.localDistance
                && late.referenceDistance == b.referenceDistance)
        #expect(abs(early.brightness - 1.8) < 1e-12 && abs(late.brightness - 2.2) < 1e-12)
    }

    // MARK: In the app

    @Test(.tags(.model)) func thePlacementSwitchIsOneUndoStepAndPlaceAtCameraFixesTheLight() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        state.scene.camera = Self.camera
        state.scene.placement = Placement(position: Self.centre)
        state.scene.lighting.lights = [Self.light(.turns)]
        state.viewport.selectedLight = .extra(0)
        let before = state.scene.lighting
        let position = before.lights[0].localPosition(camera: Self.camera, around: Self.centre)

        undoManager.asOneEvent { state.setLightPlacement(.extra(0), .travels) }
        let travelling = state.scene.lighting.lights[0]
        #expect(travelling.placement == .travels)
        #expect(simd_distance(travelling.localPosition(camera: Self.camera, around: Self.centre), position) < 1e-9)
        #expect(undoManager.undoActionName == "Light Travels with Camera")
        #expect(state.draggableLight == .extra(0), "a travelling light is dragged like any local light")

        // Place at Camera: fixed in the world at the camera, its bulb and fall-off kept in world units.
        undoManager.asOneEvent { state.placeLightAtCamera(.extra(0)) }
        let placed = state.scene.lighting.lights[0]
        #expect(placed.placement == .fixed)
        #expect(simd_distance(placed.localPosition(camera: Self.camera, around: Self.centre), Self.camera.position) < 1e-9)
        #expect(abs(placed.localRadius - 0.3) < 1e-12 && abs(placed.referenceDistance - 1.5) < 1e-12)

        undoManager.undo()
        #expect(state.scene.lighting.lights[0] == travelling)
        undoManager.undo()
        #expect(state.scene.lighting == before)
    }

    /// Follows camera's own action, reached on a travelling light (its checkbox is not shown for
    /// one, but the action is there): it must not shift the camera-frame azimuth by the camera's turn.
    @Test(.tags(.model)) func followsCameraSetOnATravellingLightHoldsItWithoutMovingIt() {
        let (state, _) = AppState.forTestsWithUndo()
        state.scene.camera = Self.camera
        state.scene.placement = Placement(position: Self.centre)
        for (follows, expected) in [(false, Light.Placement.fixed), (true, .turns)] {
            state.scene.lighting.lights = [Self.light(.travels)]
            let position = state.scene.lighting.lights[0].localPosition(camera: Self.camera, around: Self.centre)
            state.setFollowsCamera(.extra(0), follows)
            let light = state.scene.lighting.lights[0]
            #expect(light.placement == expected)
            #expect(simd_distance(light.localPosition(camera: Self.camera, around: Self.centre), position) < 1e-9)
        }
    }

    @Test(.tags(.model)) func aTravellingLightMadeDirectionalTurnsWithTheCameraFromWhereItIs() {
        let travelling = Self.light(.travels)
        let directional = travelling.changed(to: .directional, camera: Self.camera, around: Self.centre)
        #expect(directional.kind == .directional && directional.placement == .turns)
        let fixed = travelling.held(.fixed, camera: Self.camera, around: Self.centre)
        #expect(simd_distance(directional.direction(cameraYaw: Self.camera.yaw),
                              fixed.direction(cameraYaw: Self.camera.yaw)) < 1e-9)
        // Staying local, or a light that doesn't travel, changes only its kind.
        #expect(travelling.changed(to: .local, camera: Self.camera, around: Self.centre) == travelling)
        var expected = Self.light(.fixed)
        expected.kind = .directional
        #expect(Self.light(.fixed).changed(to: .directional, camera: Self.camera, around: Self.centre) == expected)
    }

    // MARK: On the GPU

    /// The box's face in the middle of the picture is lit by a point bulb on the view's axis,
    /// 0.6 camera distances from the target, at full brightness 0.4 camera distances from the
    /// bulb. From 5 units that is the fixed bulb of
    /// `ExtraLightTests.localLightFollowsInverseSquareFalloffIndependentOfCameraZoom`: 2 units
    /// from the face, which is the reference. From 8 units the bulb has moved out with the
    /// camera and its reference has grown with it.
    @Test(.tags(.gpu)) func aTravellingLightMovesAndScalesWithTheCamera() {
        var scene = ExtraLightTests.boxScene()
        var light = Light(kind: .local, azimuth: 0, elevation: 0, brightness: 1.6, falloff: 1,
                          localDistance: 0.6, localRadius: 0, referenceDistance: 0.4)
        light.travelsWithCamera = true
        scene.lighting.lights = [light]
        func expected(cameraDistance: Double) -> Float {
            let toFace = 0.6 * cameraDistance - 1, reference = 0.4 * cameraDistance
            return Float(0.5 * 1.6 * (reference / toFace) * (reference / toFace))
        }
        let near = ExtraLightTests.averages(scene, samples: 4)[ExtraLightTests.centre]
        #expect(abs(near - expected(cameraDistance: 5)) / expected(cameraDistance: 5) < 0.02, "from 5: \(near)")

        var far = scene
        far.camera.distance = 8
        let farLit = ExtraLightTests.averages(far, samples: 4)[ExtraLightTests.centre]
        #expect(abs(farLit - expected(cameraDistance: 8)) / expected(cameraDistance: 8) < 0.02, "from 8: \(farLit)")
        #expect(farLit < 0.95 * near, "a fixed bulb would light the face the same from both")

        // Made fixed where it is, it draws the same picture.
        var fixed = scene
        fixed.lighting.lights[0] = light.held(.fixed, camera: scene.camera, around: scene.placement.position)
        let fixedLit = ExtraLightTests.averages(fixed, samples: 4)[ExtraLightTests.centre]
        #expect(abs(fixedLit - near) / near < 1e-3, "travelling \(near), fixed \(fixedLit)")

        // Orbiting takes the bulb round with the camera: the face the camera now sees is lit the same.
        var side = scene
        side.camera.yaw = 90
        let sideLit = ExtraLightTests.averages(side, samples: 4)[ExtraLightTests.centre]
        #expect(abs(sideLit - near) / near < 0.02, "from the side: \(sideLit)")
    }
}
