import Foundation
import Testing
@testable import Foldscape

/// Moving the camera from the viewport (`AppState+CameraMove`): the picture follows at once,
/// the scene is written once when the move ends, and the result is what writing the camera at
/// every mouse event gave before.
@MainActor
struct CameraMoveTests {
    let state = AppState(presetLibrary: PresetLibrary(
        builtInFolder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets"),
        userFolder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets")))
    let undoManager = UndoManager()

    init() {
        undoManager.groupsByEvent = false
        state.undoManager = undoManager
    }

    @Test func pictureFollowsAtOnceAndSceneIsWrittenOnRelease() {
        let start = state.liveScene.camera
        state.moveCamera { $0.orbit(yawBy: 10, pitchBy: 0) }
        state.moveCamera { $0.orbit(yawBy: 5, pitchBy: 0) }
        #expect(state.shownScene.camera.yaw == start.yaw + 15)  // the renderer sees it now
        #expect(state.scene.camera.yaw == start.yaw + 15)       // and so does anything reading the scene
        #expect(state.liveScene.camera == start)                // but nothing was written yet
        state.commitMovingCamera()
        #expect(state.liveScene.camera.yaw == start.yaw + 15)
        #expect(state.movingCamera == nil)
    }

    @Test func aMoveBetweenKeysAddsOneKey() {
        undoManager.beginUndoGrouping()
        state.addKey()
        undoManager.endUndoGrouping()
        state.currentTime = 4
        state.moveCamera { $0.dolly(by: 2) }
        state.moveCamera { $0.dolly(by: 2) }
        #expect(state.timeline.keys.count == 1)
        state.commitMovingCamera()
        #expect(state.timeline.keys.count == 2)
        #expect(state.timeline.keys[1].scene.camera.distance == OrbitCamera().distance * 4)
    }

    @Test func anEditDuringAMoveKeepsTheMovedCamera() {
        state.moveCamera { $0.orbit(yawBy: 20, pitchBy: 0) }
        var lens = state.scene.lens
        lens.aperture = 0.02
        state.set(\.lens, to: lens, actionName: "Change Aperture")
        state.commitMovingCamera()
        #expect(state.liveScene.camera.yaw == OrbitCamera().yaw + 20)
        #expect(state.liveScene.lens.aperture == 0.02)
    }

    @Test func movingTheCursorWritesTheCameraWhereItWasMoved() {
        undoManager.beginUndoGrouping()
        state.addKey()
        undoManager.endUndoGrouping()
        state.moveCamera { $0.orbit(yawBy: 30, pitchBy: 0) }  // on the key at 0 s
        state.currentTime = 2
        #expect(state.timeline.keys[0].scene.camera.yaw == OrbitCamera().yaw + 30)
        #expect(state.movingCamera == nil)
    }

    @Test func loadingASceneDropsAMoveInProgress() {
        state.moveCamera { $0.orbit(yawBy: 40, pitchBy: 0) }
        var other = SceneModel()
        other.camera.distance = 7
        state.load(other, from: nil, actionName: "Open")
        state.commitMovingCamera()
        #expect(state.liveScene.camera == other.camera)
    }

    /// Trackpad scrolls and pinches write the camera when the gesture ends.
    @Test func scrollGesturesEndWhereTheTrackpadSaysSo() {
        #expect(!ViewportView.endsGesture(phase: .changed, momentumPhase: []))    // fingers still moving
        #expect(ViewportView.endsGesture(phase: .ended, momentumPhase: []))       // fingers lifted
        #expect(!ViewportView.endsGesture(phase: [], momentumPhase: .changed))    // coasting
        #expect(ViewportView.endsGesture(phase: [], momentumPhase: .ended))       // coasting stopped
        #expect(ViewportView.endsGesture(phase: .cancelled, momentumPhase: []))
    }

    /// A mouse wheel has no gesture phases: its clicks write the camera once, when the wheel has
    /// been still for a moment, not at every click (bug found in step 20c). Between keys this
    /// used to add a key at the first click; now the whole spin lands in one new key.
    @Test func aMouseWheelSpinIsWrittenOnceItStops() async throws {
        undoManager.beginUndoGrouping()
        state.addKey()
        undoManager.endUndoGrouping()
        state.currentTime = 4
        let still = Duration.milliseconds(500)
        state.moveCamera { $0.dolly(by: 2) }
        state.commitMovingCamera(afterStillFor: still)
        try await Task.sleep(for: .milliseconds(300))
        #expect(state.timeline.keys.count == 1)  // not written at the click
        state.moveCamera { $0.dolly(by: 2) }  // the next click, before the wheel was still
        state.commitMovingCamera(afterStillFor: still)
        try await Task.sleep(for: .milliseconds(300))
        #expect(state.timeline.keys.count == 1)  // 600 ms after the first click, but the second restarted the wait
        try await Task.sleep(for: .milliseconds(500))
        // #require, not #expect: on a loaded machine the wait can come up short, and indexing a
        // missing key would crash the whole test run instead of failing this test.
        try #require(state.timeline.keys.count == 2)
        #expect(state.timeline.keys[1].scene.camera.distance == OrbitCamera().distance * 4)
        #expect(state.movingCamera == nil)
    }
}
