import Foundation
import Testing
@testable import Foldscape

/// Step 21a: the sun that follows the camera, and swinging the sun with a drag in the picture.
@MainActor
struct SunControlTests {
    let state = AppState(presetLibrary: PresetLibrary(
        builtInFolder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets"),
        userFolder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets")))
    let undoManager = UndoManager()

    init() {
        undoManager.groupsByEvent = false
        state.undoManager = undoManager
    }

    private func asOneEvent(_ edit: () -> Void) {
        undoManager.beginUndoGrouping()
        edit()
        undoManager.endUndoGrouping()
    }

    private static func isClose(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool {
        let d = a - b
        return (d * d).sum() < 1e-20
    }

    /// The sun as the camera sees it: how far it is to the right, up and towards the viewer.
    private static func sunInView(_ scene: SceneModel) -> SIMD3<Double> {
        let toSun = scene.lighting.sunDirection(cameraYaw: scene.camera.yaw)
        let c = scene.camera
        return [(toSun * c.right).sum(), (toSun * c.up).sum(), -(toSun * c.forward).sum()]
    }

    // MARK: The switch

    @Test func switchIsSavedAndOlderFilesHaveItOff() throws {
        var scene = SceneModel()
        scene.lighting.sunFollowsCamera = true
        #expect(try SceneFile.scene(from: SceneFile.data(for: scene)) == scene)
        let older = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "sunAzimuth": 30 } } }"#
        #expect(try SceneFile.scene(from: Data(older.utf8)).lighting.sunFollowsCamera == false)
    }

    @Test func switchingNeverMovesTheSun() {
        let camera = SceneModel().camera
        for follows in [true, false] {
            var lighting = Lighting()
            lighting.sunFollowsCamera = !follows
            let switched = lighting.withSunFollowingCamera(follows, cameraYaw: camera.yaw)
            #expect(switched.sunFollowsCamera == follows)
            #expect(Self.isClose(switched.sunDirection(cameraYaw: camera.yaw),
                                 lighting.sunDirection(cameraYaw: camera.yaw)))
        }
    }

    /// The step's "done when": with the switch on, orbiting side to side keeps the light where it
    /// is in the picture. Without it the sun stays put in the world, so it moves in the picture.
    @Test func followingSunStaysPutInThePictureWhileOrbiting() {
        var scene = SceneModel()
        scene.lighting.sunFollowsCamera = true
        var turned = scene
        turned.camera.orbit(yawBy: 70, pitchBy: 0)
        #expect(Self.isClose(Self.sunInView(scene), Self.sunInView(turned)))

        scene.lighting.sunFollowsCamera = false
        turned.lighting.sunFollowsCamera = false
        #expect(!Self.isClose(Self.sunInView(scene), Self.sunInView(turned)))
    }

    @Test func azimuthZeroLightsFromBehindTheCamera() {
        var scene = SceneModel()
        scene.camera.pitch = 0  // level, so the sun's world elevation is its height in the picture
        scene.lighting.sunFollowsCamera = true
        scene.lighting.sunAzimuth = 0
        scene.lighting.sunElevation = 0
        #expect(Self.isClose(Self.sunInView(scene), [0, 0, 1]))
        scene.lighting.sunAzimuth = 90
        #expect(Self.isClose(Self.sunInView(scene), [1, 0, 0]))  // from the picture's right
    }

    @Test func undoableAsOneStep() {
        asOneEvent { state.setFollowsCamera(.sun, true) }
        #expect(state.scene.lighting.sunFollowsCamera)
        #expect(undoManager.undoActionName == "Sun Follows Camera")
        undoManager.undo()
        #expect(state.scene.lighting == Lighting())
    }

    // MARK: Blending

    /// Keys with and without the switch: the sun blends in the world and the switch flips at the
    /// halfway point without the light jumping.
    @Test func mixedSwitchesBlendWithoutAJump() {
        var a = SceneModel(), b = SceneModel()
        b.camera.orbit(yawBy: 80, pitchBy: 0)
        b.lighting.sunFollowsCamera = true
        b.lighting.sunAzimuth = 30
        func world(_ t: Double) -> SIMD3<Double> {
            let s = SceneModel.blend(a, b, t)
            return s.lighting.sunDirection(cameraYaw: s.camera.yaw)
        }
        #expect(SceneModel.blend(a, b, 0.49).lighting.sunFollowsCamera == false)
        #expect(SceneModel.blend(a, b, 0.51).lighting.sunFollowsCamera == true)
        let step = world(0.501) - world(0.499)
        #expect((step * step).sum() < 1e-4)
        a.lighting.sunFollowsCamera = true  // same switch: azimuths blend as they are
        #expect(SceneModel.blend(a, b, 0.5).lighting.sunAzimuth
                == Blend.angle(a.lighting.sunAzimuth, 30, 0.5))
    }

    /// The same on a smooth camera path, whose camera turns differently from the straight blend.
    @Test func mixedSwitchesDontJumpOnASmoothPath() {
        var timeline = Timeline()
        var scenes = [SceneModel(), SceneModel(), SceneModel()]
        scenes[1].camera.orbit(yawBy: 90, pitchBy: 0)
        scenes[1].lighting.sunFollowsCamera = true
        scenes[2].camera.orbit(yawBy: -40, pitchBy: 0)
        for (i, scene) in scenes.enumerated() { _ = timeline.addKey(scene, at: Double(i) * 4) }
        timeline.cameraPath = .smooth
        func world(_ time: Double) -> SIMD3<Double> {
            let s = timeline.scene(at: time)!
            return s.lighting.sunDirection(cameraYaw: s.camera.yaw)
        }
        let step = world(2.001) - world(1.999)  // the halfway point between keys 1 and 2
        #expect((step * step).sum() < 1e-4)
    }

    // MARK: Dragging the sun

    @Test func dragMovesTheSunWithTheHand() {
        for fromBehind in [false, true] {
            var scene = SceneModel()
            scene.lighting.sunElevation = 20
            scene.lighting.sunAzimuth = fromBehind ? remainder(scene.camera.yaw + 160, 360) : remainder(scene.camera.yaw + 20, 360)
            #expect(scene.lighting.sunIsBehindScene(seenFrom: scene.camera) == fromBehind)
            let before = Self.sunInView(scene)
            scene.lighting.swingSun(right: 10, up: 5, fromBehind: fromBehind)
            let after = Self.sunInView(scene)
            #expect(after.x > before.x)  // further right in the picture
            #expect(after.y > before.y)  // higher
        }
    }

    @Test func dragIsOneUndoStepWrittenOnRelease() {
        let start = state.scene.lighting
        state.moveLight(.sun, right: 10, up: 0, fromBehind: false)
        state.moveLight(.sun, right: 10, up: 4, fromBehind: false)
        #expect(state.shownScene.lighting.sunElevation == start.sunElevation + 4)  // the picture follows
        #expect(state.liveScene.lighting == start)                                  // nothing written yet
        asOneEvent { state.commitMovingLight() }
        #expect(state.liveScene.lighting.sunElevation == start.sunElevation + 4)
        #expect(undoManager.undoActionName == "Move Sun")
        undoManager.undo()
        #expect(state.liveScene.lighting == start)
    }

    /// A mouse wheel's camera commit can land mid-drag; it mustn't write the sun without undo.
    @Test func cameraCommitDuringASunDragLeavesTheSun() {
        let start = state.scene.lighting
        state.moveLight(.sun, right: 10, up: 0, fromBehind: false)
        state.moveCamera { $0.dolly(by: 2) }
        state.commitMovingCamera()
        #expect(state.liveScene.lighting == start)
        #expect(state.shownScene.lighting != start)  // still being dragged
    }
}
