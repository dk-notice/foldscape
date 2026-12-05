import Foundation
import Testing
@testable import Foldscape

/// The timeline in AppState (step 12d): what the inspector edits at the cursor, undo of key
/// edits (cameras never undone, except a key's camera comes and goes with it), and unsaved
/// changes. Grouping as in `UndoTests`.
@MainActor
struct TimelineUndoTests {
    let state = AppState(presetLibrary: .noPresets)
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    private func setScale(_ scale: Double) {
        var fractal = state.scene.fractal
        fractal.scale = scale
        undoManager.asOneEvent { state.set(\.fractal, to: fractal, actionName: "Change Scale") }
    }

    /// Keys at 0 s (the default) and 4 s (scale 3, camera further out), cursor at 4 s.
    private func twoKeys() {
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        state.scene.camera.distance = 10  // between keys: adds the second key (its own undo step)
        setScale(3)
    }

    // MARK: What the inspector edits

    @Test func noKeysEditsTheLiveSceneAsBefore() {
        setScale(2.5)
        #expect(state.timeline.isEmpty && state.scene.fractal.scale == 2.5)
    }

    @Test func onAKeyEditsThatKey() {
        twoKeys()
        #expect(state.timeline.moments.count == 2)
        #expect(state.timeline.sceneAtKey(1).fractal.scale == 3)
        #expect(state.timeline.sceneAtKey(1).camera.distance == 10)
        #expect(state.timeline.sceneAtKey(0).fractal.scale == Fractal().scale)
    }

    @Test func betweenKeysShowsTheBlendAndAnEditAddsAKey() {
        twoKeys()
        state.currentTime = 2
        #expect(state.isBetweenKeys)
        #expect(state.scene == state.timeline.scene(at: 2))
        setScale(4)
        #expect(state.timeline.moments.count == 3 && state.keyIndexAtCursor == 1)
        #expect(state.timeline.sceneAtKey(1).fractal.scale == 4)
        // Its camera is the blend's: on the way from the default distance out to 10.
        let distance = state.timeline.sceneAtKey(1).camera.distance
        #expect(distance > OrbitCamera().distance && distance < 10)
        undoManager.undo()
        #expect(state.timeline.moments.count == 2)
    }

    /// On a moment where only the Shape track has a key, orbiting adds a Camera key: an undo
    /// step, though moving the camera on a key isn't one (step 37b).
    @Test func orbitingThatAddsACameraKeyIsUndoable() {
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        setScale(3)
        #expect(state.timeline.track(.camera).keys.count == 1 && state.keyIndexAtCursor == 1)
        undoManager.asOneEvent { state.scene.camera.distance = 10 }
        #expect(state.timeline.track(.camera).keys.count == 2)
        #expect(undoManager.undoActionName == "Add Key")
        undoManager.undo()
        #expect(state.timeline.track(.camera).keys.count == 1)
        #expect(state.timeline.track(.shape).keys.count == 2)
    }

    /// Between keys the picture is the timeline's alone; on a key the mixer works as before.
    @Test func mixerOnlyActsOnAKey() {
        twoKeys()
        state.fillMixerB(named: "B", from: SceneModelTests.edited, actionName: "Put Scene in B")
        var mixer = state.mixer
        mixer.amount = 0.5
        undoManager.asOneEvent { state.setMixer(mixer, actionName: "Change Mix") }
        #expect(state.shownScene != state.scene)
        state.currentTime = 2
        #expect(state.shownScene == state.scene)
    }

    // MARK: Undo

    @Test func undoingAddKeyRemovesItsCamera() {
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        state.scene.camera.distance = 10
        #expect(state.timeline.moments.count == 2)
        undoManager.undo()
        #expect(state.timeline.moments.count == 1)
        // At 4 s the picture is the only key's, at the default distance: the added camera went with its key.
        #expect(state.scene.camera.distance == OrbitCamera().distance)
        undoManager.redo()
        #expect(state.timeline.moments.count == 2 && state.scene.camera.distance == 10)
    }

    /// Orbiting on a key isn't undone: undoing a shape edit keeps the camera where it is now.
    @Test func undoLeavesTheKeysCameraAlone() {
        twoKeys()
        setScale(3.5)
        state.scene.camera.orbit(yawBy: 40, pitchBy: 10)
        let moved = state.scene.camera
        undoManager.undo()
        #expect(state.scene.fractal.scale == 3)
        #expect(state.scene.camera == moved)
    }

    @Test func retimeEasingAndDeleteUndo() {
        twoKeys()
        let id = state.timeline.moments[1].id
        undoManager.asOneEvent { state.retimeKey(id: id, to: 6) }
        #expect(state.timeline.moments[1].time == 6 && state.currentTime == 6)  // the cursor went along
        undoManager.asOneEvent { state.setEasing(.hold, ofKey: id) }
        undoManager.asOneEvent { state.deleteKey(id: id) }
        #expect(state.timeline.moments.count == 1)
        undoManager.undo()
        #expect(state.timeline.moments[1].easing == .hold)
        undoManager.undo()
        #expect(state.timeline.moments[1].easing == .steady)
        undoManager.undo()
        #expect(state.timeline.moments[1].time == 4)
    }

    @Test func cameraPathIsUndoable() {
        twoKeys()
        undoManager.asOneEvent { state.setCameraPath(.straight) }
        #expect(state.timeline.cameraPath == .straight)
        undoManager.undo()
        #expect(state.timeline.cameraPath == .smooth)
    }

    /// A key dragged through the cursor (not on it when the drag began) leaves the cursor behind.
    @Test func dragThroughTheCursorLeavesIt() {
        twoKeys()
        state.currentTime = 6
        let id = state.timeline.moments[1].id
        state.beginEditDrag()
        for time in stride(from: 4.0, through: 8, by: 0.5) { state.retimeKey(id: id, to: time, cursorFollows: false) }
        state.endEditDrag(actionName: "Move Key")
        #expect(state.currentTime == 6 && state.timeline.moments[1].time == 8)
    }

    /// One drag along the ruler is one undo step.
    @Test func keyDragIsOneStep() {
        twoKeys()
        let id = state.timeline.moments[1].id
        state.beginEditDrag()
        for time in stride(from: 4.0, through: 7, by: 0.5) { state.retimeKey(id: id, to: time) }
        state.endEditDrag(actionName: "Move Key")
        undoManager.undo()
        #expect(state.timeline.moments[1].time == 4)
    }

    /// Deleting the last key keeps the picture: its scene becomes the live scene.
    @Test func deletingTheLastKeyKeepsThePicture() {
        twoKeys()
        undoManager.asOneEvent { state.deleteKey(id: state.timeline.moments[0].id) }
        let last = state.scene
        undoManager.asOneEvent { state.deleteKey(id: state.timeline.moments[0].id) }
        #expect(state.timeline.isEmpty && state.scene == last)
        undoManager.undo()
        #expect(state.timeline.moments.count == 1)
    }

    // MARK: Unsaved changes

    @Test func keysCountButTheCursorDoesNot() {
        undoManager.asOneEvent { state.addKey() }
        #expect(state.hasUnsavedChanges)
        state.markSaved()
        state.currentTime = 3
        #expect(state.hasUnsavedChanges == false)
        undoManager.undo()
        #expect(state.hasUnsavedChanges)
    }

    @Test func orbitingOnAKeyCounts() {
        undoManager.asOneEvent { state.addKey() }
        state.markSaved()
        state.scene.camera.dolly(by: 0.5)
        #expect(state.hasUnsavedChanges)
    }

    /// A file brings its timeline (cursor back at the start); undoing the open brings the old one back.
    @Test func openingAFileBringsItsTimeline() throws {
        var timeline = Timeline()
        timeline.addKey(SceneModelTests.edited, at: 2)
        let contents = try SceneFile.contents(from: SceneFile.data(for: SceneModel(), timeline: timeline))
        state.currentTime = 5
        undoManager.asOneEvent {
            state.load(contents.scene, mixer: contents.mixer, timeline: contents.timeline, from: nil,
                       actionName: "Open Scene", countsAsSaved: true)
        }
        #expect(state.timeline == timeline && state.currentTime == 0 && state.hasUnsavedChanges == false)
        #expect(state.scene == SceneModelTests.edited)  // before the first key: the first key
        undoManager.undo()
        #expect(state.timeline.isEmpty)
    }

    // MARK: Playback

    /// The time comes from the clock: two seconds after Play from 1 s is 3 s; with Loop it wraps.
    @Test func playbackTimeFollowsTheClock() {
        twoKeys()
        state.currentTime = 1
        state.loops = true
        state.play()
        let start = state.playback!.startDate
        #expect(abs(state.time(at: start.addingTimeInterval(2)) - 3) < 1e-9)
        #expect(abs(state.time(at: start.addingTimeInterval(11)) - 2) < 1e-9)  // 12 s wraps to 2 in a 10 s timeline
        state.setLoops(false)
        #expect(state.time(at: .now.addingTimeInterval(60)) == state.timeline.length)
        state.pause()
        #expect(state.isPlaying == false && state.currentTime >= 1)
    }

    /// While playing, the picture is the timeline's and the mixer rests; an edit pauses first.
    @Test func editingPausesPlayback() {
        twoKeys()
        state.currentTime = 0
        state.play()
        #expect(state.isPlaying && state.mixerApplies == false)
        setScale(2.2)
        #expect(state.isPlaying == false)
    }

    /// A camera set while playing was worked out from the cursor's scene, not the playing
    /// picture: it only pauses, and nothing is written (step 35).
    @Test func aCameraSetWhilePlayingOnlyPauses() {
        twoKeys()
        state.currentTime = 0
        state.play()
        let before = state.timeline
        var camera = state.scene.camera
        camera.distance = 3
        state.scene.camera = camera
        #expect(state.isPlaying == false)
        #expect(state.timeline == before)
    }

    @Test func nothingToPlayWithoutKeys() {
        state.play()
        #expect(state.isPlaying == false && state.canPlay == false)
    }

    // MARK: Lanes (step 38a)

    /// A clicked lane key is the selected one: Delete Key acts on that lane only. Moving the
    /// cursor off it selects the All keys row again.
    @Test func theSelectedLanesKeyIsTheOneDeleted() throws {
        twoKeys()  // at 4 s: a Camera key and a Shape key
        state.selectedLane = .shape
        let shapeKey = try #require(state.timeline.moments(in: Lane.shape.tracks).last)
        #expect(state.keyAtCursor == shapeKey && state.selectedKeyLane == .shape)
        undoManager.asOneEvent { state.deleteSelectedKey() }
        #expect(state.timeline.track(.camera).keys.map(\.time) == [0, 4])
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0])
        #expect(state.selectedKeyLane == nil && state.selectedLane == nil)  // no Shape key left here
        undoManager.undo()
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 4])
        state.currentTime = 0
        #expect(state.selectedLane == nil)
    }

    /// Dragging a lane's key keeps it selected and moves only that lane.
    @Test func movingALaneKeyKeepsItSelected() throws {
        twoKeys()
        state.selectedLane = .shape
        let id = try #require(state.timeline.moments(in: Lane.shape.tracks).last?.id)
        undoManager.asOneEvent { state.retimeKey(id: id, in: .shape, to: 6) }
        #expect(state.currentTime == 6 && state.selectedLane == .shape)
        #expect(state.timeline.track(.camera).keys.map(\.time) == [0, 4])
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 6])
    }

    @Test func aLanesPlusAndClearAreUndoable() {
        twoKeys()
        state.currentTime = 2
        let picture = state.scene
        undoManager.asOneEvent { state.addKey(in: .look) }
        #expect(undoManager.undoActionName == "Add Look Key")
        #expect(state.timeline.track(.lens).keys.map(\.time) == [0, 2])
        #expect(state.timeline.track(.camera).keys.map(\.time) == [0, 4])
        undoManager.undo()
        #expect(state.timeline.track(.lens).keys.map(\.time) == [0])
        undoManager.asOneEvent { state.clearLane(.camera) }
        #expect(state.timeline.track(.camera).keys.isEmpty)
        #expect(state.scene == picture)  // the view at the cursor became the live camera
        undoManager.undo()
        #expect(state.timeline.track(.camera).keys.map(\.time) == [0, 4])
    }
}
