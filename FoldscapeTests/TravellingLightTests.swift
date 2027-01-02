import Foundation
import Testing
import simd
@testable import Foldscape

/// Step 78-1: a local light that travels with the camera (`Light.travelsWithCamera`). It orbits
/// the camera's target, follows its turn and tilt, and counts its Distance, Radius and
/// reference distance in camera distances; the reference distance is saved with every local
/// light. Switching how a light is held never moves it.
nonisolated struct TravellingLightTests {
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

    /// Another view of the same scene: nearer, turned, tilted the other way, looking elsewhere.
    static let laterCamera = OrbitCamera(target: [-0.3, 0.4, 0.1], distance: 0.8, yaw: 120, pitch: -10)

    static func frames(mix: OrbitCamera) -> Light.Frames {
        (Light.Frame(camera: camera, centre: centre), Light.Frame(camera: laterCamera, centre: centre),
         Light.Frame(camera: mix, centre: centre))
    }

    /// Step 79: one end travels and the other doesn't. How the light is held flips at halfway,
    /// and the light is in the same place, as big and with the same fall-off either side of it.
    @Test(.tags(.model)) func aTravellingEndAndAFixedEndBlendWithoutAJump() {
        for other in [Light.Placement.fixed, .turns] {
            var a = Self.light(.travels), b = Self.light(other)
            (a.brightness, b.brightness) = (1, 3)
            (b.azimuth, b.localDistance, b.localRadius, b.referenceDistance) = (-120, 7, 0.6, 2)
            let mixCamera = OrbitCamera.blend(Self.camera, Self.laterCamera, 0.5)
            let frames = Self.frames(mix: mixCamera)
            for (from, to) in [(a, b), (b, a)] {
                let early = Light.blend(from, to, 0.5 - 1e-9, frames: frames)
                let late = Light.blend(from, to, 0.5 + 1e-9, frames: frames)
                #expect(early.placement == from.placement && late.placement == to.placement)
                #expect(simd_distance(early.localPosition(camera: mixCamera, around: Self.centre),
                                      late.localPosition(camera: mixCamera, around: Self.centre)) < 1e-6)
                #expect(abs(early.worldRadius(camera: mixCamera) - late.worldRadius(camera: mixCamera)) < 1e-6)
                #expect(abs(early.worldReferenceDistance(camera: mixCamera)
                            - late.worldReferenceDistance(camera: mixCamera)) < 1e-6)
                #expect(abs(early.brightness - 2) < 1e-6 && abs(late.brightness - 2) < 1e-6)
                // The ends are the keys themselves, and just inside them the light has hardly moved.
                #expect(Light.blend(from, to, 0, frames: frames) == from && Light.blend(from, to, 1, frames: frames) == to)
                let nearlyFrom = Light.blend(from, to, 1e-9, frames: Self.frames(mix: Self.camera))
                #expect(simd_distance(nearlyFrom.localPosition(camera: Self.camera, around: Self.centre),
                                      from.localPosition(camera: Self.camera, around: Self.centre)) < 1e-6)
            }
        }
    }

    /// In a deep zoom a fixed bulb's distances, counted in camera distances, are past what a
    /// tile takes (Full at 2 from 0.00001 units is 200,000, the tile's end 1000): the blend
    /// must not hold them to the tiles' ranges, or the light jumps beside its own key.
    @Test(.tags(.model)) func inADeepZoomTheFixedEndIsNotHeldToTheTilesRanges() {
        let deep = OrbitCamera(target: [0.5, -0.2, 0.3], distance: 0.00001, yaw: 35, pitch: 20)
        let frame = Light.Frame(camera: deep, centre: Self.centre)
        var travelling = Self.light(.travels), fixed = Self.light(.fixed)
        (travelling.localDistance, travelling.localRadius, travelling.referenceDistance) = (0.4, 0.02, 0.1)
        (fixed.localDistance, fixed.localRadius, fixed.referenceDistance) = (3.5, 0.25, 2)
        #expect(fixed.referenceDistance / deep.distance > Light.referenceDistanceRange.upperBound
                && simd_distance(fixed.localPosition(camera: deep, around: Self.centre), deep.target) / deep.distance
                    > Light.localDistanceRange.upperBound, "the scene is past both ranges")
        for (from, to) in [(fixed, travelling), (travelling, fixed)] {
            let t = from.placement == .fixed ? 1e-9 : 1 - 1e-9
            let beside = Light.blend(from, to, t, frames: (frame, frame, frame))
            #expect(simd_distance(beside.localPosition(camera: deep, around: Self.centre),
                                  fixed.localPosition(camera: deep, around: Self.centre)) < 1e-6)
            #expect(abs(beside.worldReferenceDistance(camera: deep) - 2) < 1e-6)
            #expect(abs(beside.worldRadius(camera: deep) - 0.25) < 1e-6)
        }
    }

    /// A lamp carried to a spot and left there rides with the camera over the whole blend (the
    /// same place in the picture, size and fall-off) and ends exactly where it was left.
    @Test(.tags(.model)) func aLampLeftBehindRidesWithTheCameraUntilItIsLeft() {
        let carried = Self.light(.travels)
        let left = carried.held(.fixed, camera: Self.laterCamera, around: Self.centre)
        let home = Self.placeInFrame(carried, Self.camera)
        for t in [0.1, 0.45, 0.55, 0.9] {
            let camera = OrbitCamera.blend(Self.camera, Self.laterCamera, t)
            let mix = Light.blend(carried, left, t, frames: Self.frames(mix: camera))
            #expect(mix.placement == (t < 0.5 ? .travels : .fixed))
            #expect(simd_distance(Self.placeInFrame(mix, camera), home) < 1e-9, "moved in the frame at \(t)")
            #expect(abs(mix.worldRadius(camera: camera) / camera.distance - 0.3) < 1e-9)
            #expect(abs(mix.worldReferenceDistance(camera: camera) / camera.distance - 1.5) < 1e-9)
        }
    }

    /// The Lights track holds no camera: with Camera and Lights keys at different times, the
    /// blend reads the Camera track's camera at each Lights key's time and now. After the key
    /// that leaves the lamp, the camera moves on and the lamp stays in the world.
    @Test(.tags(.model)) func cameraAndLightsKeysAtDifferentTimesHandTheLampOverInPlace() throws {
        var live = SceneModel()
        live.placement.position = Self.centre
        var timeline = Timeline()
        var view = live
        view.camera = Self.camera
        timeline.addKey(view, at: 0, in: [.camera])
        view.camera = Self.laterCamera
        timeline.addKey(view, at: 4, in: [.camera])

        let carried = Self.light(.travels)
        let cameraWhenLeft = try #require(timeline.camera(at: 3))
        let left = carried.held(.fixed, camera: cameraWhenLeft, around: Self.centre)
        var lit = live
        lit.lighting.lights = [carried]
        timeline.addKey(lit, at: 1, in: [.lights])
        lit.lighting.lights = [left]
        timeline.addKey(lit, at: 3, in: [.lights])

        let home = Self.placeInFrame(carried, Self.camera)
        for time in [0.5, 1.5, 1.9, 2.1, 2.9] {
            let scene = timeline.scene(at: time, over: live)
            #expect(simd_distance(Self.placeInFrame(scene.lighting.lights[0], scene.camera), home) < 1e-9,
                    "moved in the frame at \(time)")
        }
        let after = timeline.scene(at: 4, over: live)
        #expect(after.camera == Self.laterCamera && after.lighting.lights[0] == left)
        #expect(simd_distance(after.lighting.lights[0].localPosition(camera: after.camera, around: Self.centre),
                              carried.localPosition(camera: cameraWhenLeft, around: Self.centre)) < 1e-9)
    }

    /// The Mixer has one view for both ends: the light crosses halfway in place there too.
    @Test(.tags(.model)) func theMixerBlendsATravellingLightIntoAFixedOneWithoutAJump() {
        var scene = SceneModel()
        scene.camera = Self.camera
        scene.placement.position = Self.centre
        scene.lighting.lights = [Self.light(.travels)]
        var other = scene
        var fixed = Self.light(.fixed)
        (fixed.azimuth, fixed.localDistance) = (-120, 7)
        other.lighting.lights = [fixed]
        let b = Mixer.Channel(name: "B", from: other)
        func place(_ amount: Double) -> SIMD3<Double> {
            b.blended(into: scene, amount).lighting.lights[0].localPosition(camera: Self.camera, around: Self.centre)
        }
        #expect(simd_distance(place(0.5 - 1e-9), place(0.5 + 1e-9)) < 1e-6)
        #expect(simd_distance(place(1e-9), place(0)) < 1e-6 && simd_distance(place(1 - 1e-9), place(1)) < 1e-6)
        #expect(simd_distance(place(0), place(1)) > 1, "the two ends are far apart")
    }

    // MARK: In the app

    @Test(.tags(.model)) @MainActor func thePlacementSwitchIsOneUndoStepAndPlaceAtCameraFixesTheLight() {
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

    /// Step 79's button: the travelling bulb made Fixed where it is, as one undo step with a
    /// name of its own; on a bulb that is Fixed already it does nothing.
    @Test(.tags(.model)) @MainActor func leaveItHereFixesATravellingLightWhereItIsAsOneUndoStep() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        state.scene.camera = Self.camera
        state.scene.placement = Placement(position: Self.centre)
        state.scene.lighting.lights = [Self.light(.travels)]
        let before = state.scene.lighting
        let light = before.lights[0]
        let position = light.localPosition(camera: Self.camera, around: Self.centre)

        undoManager.asOneEvent { state.leaveLightHere(.extra(0)) }
        let left = state.scene.lighting.lights[0]
        #expect(left.placement == .fixed && undoManager.undoActionName == "Leave Light Here")
        #expect(simd_distance(left.localPosition(camera: Self.laterCamera, around: Self.centre), position) < 1e-9,
                "it is where it was, whatever camera looks at it now")
        #expect(abs(left.worldRadius(camera: Self.laterCamera) - light.worldRadius(camera: Self.camera)) < 1e-9)
        #expect(abs(left.worldReferenceDistance(camera: Self.laterCamera)
                    - light.worldReferenceDistance(camera: Self.camera)) < 1e-9)

        state.leaveLightHere(.extra(0))
        #expect(state.scene.lighting.lights[0] == left)
        undoManager.undo()
        #expect(state.scene.lighting == before, "the second press recorded nothing")
    }

    /// Follows camera's own action, reached on a travelling light (its checkbox is not shown for
    /// one, but the action is there): it must not shift the camera-frame azimuth by the camera's turn.
    @Test(.tags(.model)) @MainActor func followsCameraSetOnATravellingLightHoldsItWithoutMovingIt() {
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
    @Test(.tags(.gpu)) @MainActor func aTravellingLightMovesAndScalesWithTheCamera() {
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

    // MARK: The aim (step 81-1)

    /// A local light's beam points at a spot (`aimOffset`), written in the terms the light is
    /// held in. Switching how it is held leaves the beam on that spot, and a light with no aim
    /// of its own points at the middle of what it stands around.
    @Test(.tags(.model)) func switchingHowALightIsHeldLeavesItsBeamOnTheSameSpot() {
        #expect(Self.light(.fixed).aimPoint(camera: Self.camera, around: Self.centre) == Self.centre)
        #expect(Self.light(.turns).aimPoint(camera: Self.camera, around: Self.centre) == Self.centre)
        #expect(Self.light(.travels).aimPoint(camera: Self.camera, around: Self.centre) == Self.camera.target)
        for from in Light.Placement.allCases {
            var before = Self.light(from)
            before.aimOffset = [0.4, -0.3, 0.2]
            let spot = before.aimPoint(camera: Self.camera, around: Self.centre)
            for to in Light.Placement.allCases {
                let after = before.held(to, camera: Self.camera, around: Self.centre)
                let moved = simd_distance(after.aimPoint(camera: Self.camera, around: Self.centre), spot)
                #expect(moved < 1e-9, "\(from) → \(to) moved the aim by \(moved)")
            }
            // Follows camera's own switch turns the aim with the light.
            if from != .travels {
                let switched = before.withFollowingCamera(from == .fixed, cameraYaw: Self.camera.yaw)
                #expect(simd_distance(switched.aimPoint(camera: Self.camera, around: Self.centre), spot) < 1e-9)
            }
        }
        // A light that turns with the camera carries its aim round the shape's middle with it.
        var turning = Self.light(.turns)
        turning.aimOffset = [0.4, -0.3, 0.2]
        var turned = Self.camera
        turned.yaw += 90
        let quarterTurn = turning.aimPoint(camera: turned, around: Self.centre) - Self.centre
        let start = turning.aimPoint(camera: Self.camera, around: Self.centre) - Self.centre
        #expect(abs(simd_dot(quarterTurn, start) - start.y * start.y) < 1e-9 && abs(quarterTurn.y - start.y) < 1e-12)
    }

    /// Ends held differently: the beam's spot doesn't jump where the holding flips at halfway,
    /// and a lamp left behind ends with its beam where it was left.
    @Test(.tags(.model)) func aBlendBetweenEndsHeldDifferentlyKeepsTheBeamFromJumping() {
        let mixCamera = OrbitCamera.blend(Self.camera, Self.laterCamera, 0.5)
        let frames = Self.frames(mix: mixCamera)
        for (one, other) in [(Light.Placement.travels, Light.Placement.fixed), (.travels, .turns), (.fixed, .turns)] {
            var a = Self.light(one), b = Self.light(other)
            (a.aimOffset, b.aimOffset) = ([0.4, -0.3, 0.2], [-0.5, 0.1, 0.6])
            b.azimuth = -120
            for (from, to) in [(a, b), (b, a)] {
                let early = Light.blend(from, to, 0.5 - 1e-9, frames: frames)
                let late = Light.blend(from, to, 0.5 + 1e-9, frames: frames)
                #expect(early.placement == from.placement && late.placement == to.placement)
                #expect(simd_distance(early.aimPoint(camera: mixCamera, around: Self.centre),
                                      late.aimPoint(camera: mixCamera, around: Self.centre)) < 1e-6,
                        "\(from.placement) → \(to.placement)")
            }
        }
        var carried = Self.light(.travels)
        carried.aimOffset = [0.1, 0.2, -0.3]
        let left = carried.held(.fixed, camera: Self.laterCamera, around: Self.centre)
        let nearlyLeft = Light.blend(carried, left, 1 - 1e-9, frames: Self.frames(mix: Self.laterCamera))
        #expect(simd_distance(nearlyLeft.aimPoint(camera: Self.laterCamera, around: Self.centre),
                              left.aimPoint(camera: Self.laterCamera, around: Self.centre)) < 1e-6)
        // Two ends held alike blend their aims straight.
        var c = Self.light(.fixed), d = Self.light(.fixed)
        (c.aimOffset, d.aimOffset) = ([1, 0, 0], [0, 2, 0])
        #expect(Light.blend(c, d, 0.25, frames: frames).aimOffset == [0.75, 0.5, 0])
    }

    // MARK: A headlight left behind (step 81-2)

    static func headlight(ahead: Double, beamWidth: Double) -> Light {
        var light = Light.headlight
        (light.distanceAhead, light.size, light.beamWidth, light.beamEdge) = (ahead, 24, beamWidth, 0.3)
        (light.brightness, light.falloff, light.colour) = (1.7, 0.8, [1, 0.8, 0.6])
        return light
    }

    /// How far apart two lights are as the renderer gets them, kind aside: the largest
    /// difference in any number, distances counted against the camera's.
    static func difference(_ a: Light, _ b: Light, camera: OrbitCamera) -> Float {
        let placement = Placement(position: centre)
        let (one, other) = (ExtraLightUniforms(a, camera: camera, placement: placement),
                            ExtraLightUniforms(b, camera: camera, placement: placement))
        let scale = Float(camera.distance)
        return [simd_distance(one.direction, other.direction) / scale,
                simd_distance(one.light, other.light), simd_distance(one.axis, other.axis),
                abs(one.referenceDistance - other.referenceDistance) / scale,
                abs(one.bulbRadius - other.bulbRadius) / scale,
                abs(one.beamCosOuter - other.beamCosOuter), abs(one.beamCosInner - other.beamCosInner),
                abs(one.falloff - other.falloff), abs(one.cosRadius - other.cosRadius)].max() ?? 0
    }

    /// A headlight is the same lamp as the travelling local light it is written as: the
    /// renderer gets the same place, bulb, fall-off and beam from either, at the camera, ahead
    /// of it, on the target and past it, from any camera. Fixed where it is, it is still the
    /// same lamp for the camera it was left from.
    @Test(.tags(.model)) func aHeadlightIsTheSameLampAsTheLocalLightItIsWrittenAs() {
        for ahead in [0, 0.4, 1, 1.7] {
            for beamWidth in [Light.allRoundBeam, 40] {
                let headlight = Self.headlight(ahead: ahead, beamWidth: beamWidth)
                let local = headlight.asTravellingLocal
                #expect(local.kind == .local && local.placement == .travels)
                #expect(local == local.clamped(), "its numbers are inside their ranges")
                for camera in [Self.camera, Self.laterCamera] {
                    #expect(Self.difference(headlight, local, camera: camera) < 1e-5,
                            "travelling, \(ahead) ahead, beam \(beamWidth)")
                    let left = local.held(.fixed, camera: camera, around: Self.centre)
                    #expect(left.placement == .fixed)
                    #expect(Self.difference(headlight, left, camera: camera) < 1e-5,
                            "fixed, \(ahead) ahead, beam \(beamWidth)")
                }
            }
        }
        // A light that is no headlight is left as it is.
        #expect(Self.light(.turns).asTravellingLocal == Self.light(.turns))
    }

    /// The button on a headlight: it becomes a Fixed local light where it is, the same lamp
    /// for the camera it was left from, as one undo step; the camera then moves on without
    /// it, and the headlight switched on again is the one that was left.
    @Test(.tags(.model)) @MainActor func leaveItHereMakesAHeadlightAFixedLocalLightAsOneUndoStep() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        state.scene.camera = Self.camera
        state.scene.placement = Placement(position: Self.centre)
        let headlight = Self.headlight(ahead: 0.4, beamWidth: 40)
        state.scene.lighting.lights = [headlight]
        let before = state.scene.lighting

        undoManager.asOneEvent { state.leaveLightHere(.extra(0)) }
        let left = state.scene.lighting.lights[0]
        #expect(left.kind == .local && left.placement == .fixed)
        #expect(undoManager.undoActionName == "Leave Headlight Here")
        #expect(Self.difference(headlight, left, camera: Self.camera) < 1e-5)
        let place = Self.camera.position + 0.4 * Self.camera.distance * Self.camera.forward
        #expect(simd_distance(left.localPosition(camera: Self.laterCamera, around: Self.centre), place) < 1e-9,
                "it stays in the world when the camera moves on")

        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights.count == 2 && state.scene.lighting.lights[1] == headlight)
        undoManager.undo()
        undoManager.undo()
        #expect(state.scene.lighting == before)
    }

    /// A headlight at one end and the light it was left as at the other: one lamp all the
    /// way. It never dims, rides on the camera's line of sight with its beam straight ahead,
    /// and ends as the light that was left. (Two other kinds in one place still dim and swap:
    /// `ExtraLightTests.differentKindsSwapAtHalfwayInTheDark`.)
    @Test(.tags(.model)) func aHeadlightHandsOverToTheLightItWasLeftAsWithoutDimming() {
        let headlight = Self.headlight(ahead: 0.4, beamWidth: 40)
        let left = headlight.asTravellingLocal.held(.fixed, camera: Self.laterCamera, around: Self.centre)
        var a = Lighting(), b = Lighting()
        (a.lights, b.lights) = ([headlight], [left])
        for (from, to, flip) in [(a, b, false), (b, a, true)] {
            for step in [1e-9, 0.25, 0.5 - 1e-9, 0.5 + 1e-9, 0.75, 1 - 1e-9] {
                // `t` counts from the headlight's end, whichever way the blend runs.
                let t = flip ? 1 - step : step
                let camera = OrbitCamera.blend(Self.camera, Self.laterCamera, t)
                let frames = flip
                    ? (Light.Frame(camera: Self.laterCamera, centre: Self.centre),
                       Light.Frame(camera: Self.camera, centre: Self.centre),
                       Light.Frame(camera: camera, centre: Self.centre))
                    : Self.frames(mix: camera)
                let mix = Lighting.blend(from, to, step, frames: frames).lights[0]
                #expect(abs(mix.brightness - headlight.brightness) < 1e-9, "dimmed at \(t)")
                // What a headlight carried by the blended camera would be.
                #expect(Self.difference(headlight, mix, camera: camera) < 1e-4, "off the line of sight at \(t)")
            }
            let frames = Self.frames(mix: Self.camera)
            #expect(Lighting.blend(from, to, 0, frames: frames) == from)
            #expect(Lighting.blend(from, to, 1, frames: frames) == to)
        }
    }

    /// Pressed while a clip plays, the button works on the moment playback stops at: until
    /// the pause the scene is still the one from where Play began, and the headlight
    /// remembered for the Headlight row would be that moment's, not the one left.
    @Test(.tags(.model)) @MainActor func leaveItHereWhilePlayingRemembersTheHeadlightOfThatMoment() throws {
        let (state, undoManager) = AppState.forTestsWithUndo()
        var start = SceneModel()
        start.lighting.lights = [Self.headlight(ahead: 0.4, beamWidth: 40)]
        start.lighting.lights[0].brightness = 1
        var end = start
        end.lighting.lights[0].brightness = 5
        var timeline = Timeline()
        timeline.addKey(start, at: 0, in: [.lights])
        timeline.addKey(end, at: 6, in: [.lights])
        undoManager.asOneEvent {
            state.load(start, mixer: Mixer(), timeline: timeline, from: nil, actionName: "Open Scene", countsAsSaved: true)
        }
        #expect(state.scene.lighting.lights[0].brightness == 1)
        // Three seconds into playing from the start: the clock set back, not waited for.
        state.playback = Playback(startTime: 0, startInstant: .now - .seconds(3))

        undoManager.asOneEvent { state.leaveLightHere(.extra(0)) }
        #expect(state.isPlaying == false)
        let left = state.scene.lighting.lights[0]
        #expect(left.kind == .local && left.brightness > 2 && left.brightness < 5)
        let remembered = try #require(state.viewport.lastHeadlight)
        #expect(abs(remembered.brightness - left.brightness) < 1e-9,
                "remembered at brightness \(remembered.brightness), left at \(left.brightness)")
    }
}
