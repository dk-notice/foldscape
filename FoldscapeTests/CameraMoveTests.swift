import Foundation
import Testing
@testable import Foldscape

/// Moving the camera from the viewport (`AppState+CameraMove`): the picture follows at once,
/// the scene is written once when the move ends, and the result is what writing the camera at
/// every mouse event gave before.
@MainActor
struct CameraMoveTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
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
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        state.moveCamera { $0.dolly(by: 2) }
        state.moveCamera { $0.dolly(by: 2) }
        #expect(state.timeline.moments.count == 1)
        state.commitMovingCamera()
        #expect(state.timeline.moments.count == 2)
        #expect(state.timeline.sceneAtKey(1).camera.distance == OrbitCamera().distance * 4)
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
        undoManager.asOneEvent { state.addKey() }
        state.moveCamera { $0.orbit(yawBy: 30, pitchBy: 0) }  // on the key at 0 s
        state.currentTime = 2
        #expect(state.timeline.sceneAtKey(0).camera.yaw == OrbitCamera().yaw + 30)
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
        #expect(ViewportView.endsGesture(phase: .changed, momentumPhase: []) == false)    // fingers still moving
        #expect(ViewportView.endsGesture(phase: .ended, momentumPhase: []))       // fingers lifted
        #expect(ViewportView.endsGesture(phase: [], momentumPhase: .changed) == false)    // coasting
        #expect(ViewportView.endsGesture(phase: [], momentumPhase: .ended))       // coasting stopped
        #expect(ViewportView.endsGesture(phase: .cancelled, momentumPhase: []))
    }

    /// A mouse wheel has no gesture phases: its clicks write the camera once, when the wheel has
    /// been still for a moment, not at every click (bug found in step 20c). Between keys this
    /// used to add a key at the first click; now the whole spin lands in one new key.
    ///
    /// No fixed waits (they failed on a loaded machine): the test awaits the commit tasks
    /// themselves. They run on the main actor, so nothing commits before the test awaits.
    @Test func aMouseWheelSpinIsWrittenOnceItStops() async throws {
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        let still = Duration.milliseconds(500)
        state.moveCamera { $0.dolly(by: 2) }
        state.commitMovingCamera(afterStillFor: still)
        let firstWait = try #require(state.stillWheelCommit)
        #expect(state.timeline.moments.count == 1)  // not written at the click
        let clock = ContinuousClock()
        let secondClick = clock.now
        state.moveCamera { $0.dolly(by: 2) }  // the next click, before the wheel was still
        // The click cancelled the first wait, which then writes nothing. Awaited before the
        // second wait starts, so only the first one can have written.
        #expect(firstWait.isCancelled)
        await firstWait.value
        #expect(state.timeline.moments.count == 1)
        state.commitMovingCamera(afterStillFor: still)
        await state.stillWheelCommit?.value
        #expect(clock.now - secondClick >= still)  // written only once the wheel was still
        // #require, not #expect: indexing a missing key would crash the whole test run.
        try #require(state.timeline.moments.count == 2)
        #expect(state.timeline.sceneAtKey(1).camera.distance == OrbitCamera().distance * 4)
        #expect(state.movingCamera == nil)
    }

    /// Every unobserved drag path (camera, light, placement) wakes a paused viewport immediately.
    @Test func unobservedMovesWakePausedViewport() {
        var wakes = 0
        state.onViewportNeedsRedraw = { wakes += 1 }
        state.moveCamera { $0.orbit(yawBy: 5, pitchBy: 0) }
        state.moveLight(.sun, right: 5, up: 0, fromBehind: false)
        state.placeLight(.sun, inView: SIMD3(0, 0, 1))
        state.turnFractal(right: 5, up: 0)
        state.slideFractal(rightFraction: 0.1, upFraction: 0)
        #expect(wakes == 5)
    }

    /// The orbit pivot reticle callback fires whenever `target` moves (pan, lookAt, resetCamera)
    /// and stays quiet during plain orbit around a fixed target.
    @Test func pivotCallbackFiresOnlyWhenTargetMoves() {
        var flashes = 0
        state.onPivotMoved = { flashes += 1 }
        state.moveCamera { $0.orbit(yawBy: 20, pitchBy: -10) }
        #expect(flashes == 0)
        state.moveCamera { $0.pan(rightFraction: 0.1, upFraction: 0) }
        #expect(flashes == 1)
        state.commitMovingCamera()
        state.resetCamera()
        #expect(flashes == 2)
        state.resetCamera()
        #expect(flashes == 2)  // already at default target
    }
}
