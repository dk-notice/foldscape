import AppKit
import Foundation
import Testing
@testable import Foldscape

/// Moving the camera from the viewport (`AppState+CameraMove`): the picture follows at once,
/// the scene is written once when the move ends, and the result is what writing the camera at
/// every mouse event gave before.
@Suite(.tags(.model))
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
        let still = Duration.milliseconds(50)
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

    /// Trackpad two-finger drag orbits (Shift pans) using both X and Y deltas with no momentum
    /// coasting, unless `trackpadScrollZooms` is enabled; mouse wheel zooms with optional inversion.
    @Test func scrollRoutingSeparatesTrackpadAndMouse() {
        // Default trackpad: two-finger drag orbits on both axes.
        let orbit = ViewportView.scrollAction(
            deltaX: 10, deltaY: -20, hasPreciseDeltas: true, modifiers: [], momentumPhase: [],
            trackpadScrollZooms: false, invertMouseScrollZoom: false)
        #expect(orbit == .orbit(yawDegrees: -10 * ViewportView.orbitSpeed, pitchDegrees: -20 * ViewportView.orbitSpeed))

        // Trackpad Shift + two-finger drag pans on both axes.
        let pan = ViewportView.scrollAction(
            deltaX: 12, deltaY: -8, hasPreciseDeltas: true, modifiers: .shift, momentumPhase: [],
            trackpadScrollZooms: false, invertMouseScrollZoom: false)
        #expect(pan == .pan(dx: 12, dy: 8))

        // Trackpad momentum coasting is ignored in every mode.
        #expect(ViewportView.scrollAction(
            deltaX: 5, deltaY: 5, hasPreciseDeltas: true, modifiers: [], momentumPhase: .changed,
            trackpadScrollZooms: false, invertMouseScrollZoom: false) == .ignore)
        #expect(ViewportView.scrollAction(
            deltaX: 0, deltaY: 5, hasPreciseDeltas: true, modifiers: [], momentumPhase: .changed,
            trackpadScrollZooms: true, invertMouseScrollZoom: false) == .ignore)

        // Trackpad with `trackpadScrollZooms`: zooms instead of orbiting.
        let trackpadZoom = ViewportView.scrollAction(
            deltaX: 4, deltaY: 10, hasPreciseDeltas: true, modifiers: [], momentumPhase: [],
            trackpadScrollZooms: true, invertMouseScrollZoom: false)
        #expect(trackpadZoom == .zoom(factor: exp(-10 * ViewportView.preciseScrollSpeed)))

        // Trackpad Option-scroll still changes field of view.
        let trackpadFov = ViewportView.scrollAction(
            deltaX: 0, deltaY: 10, hasPreciseDeltas: true, modifiers: .option, momentumPhase: [],
            trackpadScrollZooms: false, invertMouseScrollZoom: false)
        #expect(trackpadFov == .zoomFieldOfView(factor: exp(-10 * ViewportView.preciseScrollSpeed)))

        // Zero-delta events (e.g. trackpad `.mayBegin`/`.ended`, horizontal wheel tilts) are ignored.
        #expect(ViewportView.scrollAction(
            deltaX: 0, deltaY: 0, hasPreciseDeltas: true, modifiers: [], momentumPhase: [],
            trackpadScrollZooms: false, invertMouseScrollZoom: false) == .ignore)
        #expect(ViewportView.scrollAction(
            deltaX: 5, deltaY: 0, hasPreciseDeltas: true, modifiers: [], momentumPhase: [],
            trackpadScrollZooms: true, invertMouseScrollZoom: false) == .ignore)
        #expect(ViewportView.scrollAction(
            deltaX: 2, deltaY: 0, hasPreciseDeltas: false, modifiers: [], momentumPhase: [],
            trackpadScrollZooms: false, invertMouseScrollZoom: false) == .ignore)

        // Mouse wheel zooms, and `invertMouseScrollZoom` flips the direction.
        let mouseZoom = ViewportView.scrollAction(
            deltaX: 0, deltaY: 2, hasPreciseDeltas: false, modifiers: [], momentumPhase: [],
            trackpadScrollZooms: false, invertMouseScrollZoom: false)
        let mouseInverted = ViewportView.scrollAction(
            deltaX: 0, deltaY: 2, hasPreciseDeltas: false, modifiers: [], momentumPhase: [],
            trackpadScrollZooms: false, invertMouseScrollZoom: true)
        #expect(mouseZoom == .zoom(factor: exp(-2 * ViewportView.lineScrollSpeed)))
        #expect(mouseInverted == .zoom(factor: exp(2 * ViewportView.lineScrollSpeed)))
    }

    /// Navigation preferences persist in the injected `UserDefaults` suite across relaunches.
    @Test func navigationPreferencesPersist() throws {
        let suite = "FoldscapeTests.navPrefs.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = AppState.forTests(userDefaults: defaults)
        #expect(first.viewport.trackpadScrollZooms == false)
        #expect(first.viewport.invertMouseScrollZoom == false)
        first.viewport.trackpadScrollZooms = true
        first.viewport.invertMouseScrollZoom = true
        let second = AppState.forTests(userDefaults: defaults)
        #expect(second.viewport.trackpadScrollZooms == true)
        #expect(second.viewport.invertMouseScrollZoom == true)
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

    /// Camera Memory Slots [1–4] save, recall without altering the fractal or adding undo steps,
    /// flash the pivot reticle when target moves, undo/redo saves and clears, and show a notice
    /// when recalling an empty slot.
    @Test func cameraSlotsSaveRecallClearAndLeaveFractalUntouched() {
        var pivotFlashes = 0
        state.onPivotMoved = { pivotFlashes += 1 }
        let angleA = OrbitCamera(target: [0.4, 0.2, -0.1], distance: 2.5, yaw: 30, pitch: 15, fieldOfView: 48)
        let angleB = OrbitCamera(target: [-0.3, 0.5, 0.2], distance: 4.1, yaw: -75, pitch: -20, fieldOfView: 36)

        // Recalling an empty slot leaves the camera untouched and posts a notice.
        state.recallCameraSlot(0)
        #expect(state.viewport.notice?.contains("Slot 1") == true)

        // Save slot 1, change fractal + camera, save slot 2, then recall slot 1: only camera changes.
        state.scene.camera = angleA
        undoManager.asOneEvent { state.saveCameraSlot(0) }
        #expect(state.cameraSlots[0] == angleA)
        #expect(state.cameraSlots.matches(angleA, at: 0))

        undoManager.asOneEvent { state.set(\.fractal.scale, to: 2.4, actionName: "Change Scale") }
        let editedFractal = state.scene.fractal
        state.scene.camera = angleB
        undoManager.asOneEvent { state.saveCameraSlot(1) }

        let beforeRecallUndoName = undoManager.undoActionName
        let flashesBefore = pivotFlashes
        state.recallCameraSlot(0)
        #expect(state.scene.camera == angleA)
        #expect(state.scene.fractal == editedFractal)
        #expect(undoManager.undoActionName == beforeRecallUndoName)
        #expect(pivotFlashes == flashesBefore + 1)

        // Clicking an empty slot saves it; clicking a filled slot recalls it; overwrite replaces it.
        state.clickCameraSlot(2)
        #expect(state.cameraSlots[2] == angleA)
        state.scene.camera = angleB
        state.clickCameraSlot(2, overwrite: true)
        #expect(state.cameraSlots[2] == angleB)

        // Clear slot and undo restores it.
        undoManager.asOneEvent { state.clearCameraSlot(0) }
        #expect(state.cameraSlots[0] == nil)
        undoManager.undo()
        #expect(state.cameraSlots[0] == angleA)

        // Deep close-up slot matching scales tolerance with distance so zooming closer clears active state.
        let macro = OrbitCamera(target: [0.1, 0.2, 0.3], distance: 1e-5, yaw: 10, pitch: 5)
        var macroZoomed = macro
        macroZoomed.distance = 2e-6
        var macroSlots = CameraSlots()
        macroSlots[0] = macro
        #expect(macroSlots.matches(macro, at: 0))
        #expect(macroSlots.matches(macroZoomed, at: 0) == false)
    }

    /// Space pressed before a mouse wheel's move is written: the move is written first, so its
    /// timer has nothing left to write. It used to write into the playing clip, which paused it
    /// and dropped the move.
    @Test func playingRightAfterAWheelClickKeepsTheMoveAndPlaysOn() async {
        undoManager.asOneEvent { state.addKey() }
        state.moveCamera { $0.dolly(by: 2) }
        state.commitMovingCamera(afterStillFor: .milliseconds(20))
        let wait = state.stillWheelCommit
        state.play()
        await wait?.value
        #expect(state.isPlaying)
        #expect(state.movingCamera == nil)
        #expect(state.timeline.sceneAtKey(0).camera.distance == OrbitCamera().distance * 2)
        state.pause()
    }

    /// A double-click in the picture while a clip plays stops it first, as a drag does: the
    /// probe's answer was measured on a picture that playback had already moved on from, and
    /// was dropped.
    @Test func aDoubleClickWhilePlayingPausesTheClip() throws {
        undoManager.asOneEvent { state.applyQuickLoop(.turntable360) }
        let view = ViewportView(state: state)
        view.frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let click = try #require(NSEvent.mouseEvent(with: .leftMouseDown, location: CGPoint(x: 100, y: 100),
                                                    modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
                                                    eventNumber: 0, clickCount: 2, pressure: 1))
        state.play()
        #expect(state.isPlaying)
        view.mouseDown(with: click)
        #expect(state.isPlaying == false)
    }
}
