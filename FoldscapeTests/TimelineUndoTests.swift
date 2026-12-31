import Foundation
import Testing
@testable import Foldscape

/// The timeline in AppState (step 12d): what the inspector edits at the cursor, undo of key
/// edits (cameras never undone, except a key's camera comes and goes with it), and unsaved
/// changes. Grouping as in `UndoTests`.
@Suite(.tags(.model))
@MainActor
struct TimelineUndoTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    private func setScale(_ scale: Double) {
        state.setScale(scale, asOneEventIn: undoManager)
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

    /// A light or the fractal still being dragged in the picture belongs to the key where the
    /// drag began: moving the cursor (a key command mid-drag) writes it there first, as it does a
    /// moving camera, instead of carrying it to the key at the new cursor.
    @Test func movingTheCursorWritesADraggedLightAndPlacementWhereTheyWereMoved() {
        twoKeys()
        let before = state.timeline
        state.moveLight(.sun, right: 30, up: 10, fromBehind: false)
        state.turnFractal(right: 20, up: 0)
        undoManager.asOneEvent { state.currentTime = 0 }
        #expect(state.movingLighting == nil && state.movingPlacement == nil)
        #expect(state.timeline.sceneAtKey(1).lighting.sun != before.sceneAtKey(1).lighting.sun)
        #expect(state.timeline.sceneAtKey(1).placement != before.sceneAtKey(1).placement)
        #expect(state.timeline.sceneAtKey(0) == before.sceneAtKey(0))
        #expect(state.scene == state.timeline.sceneAtKey(0))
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

    /// Reopening the open file after orbiting on one of its keys (and answering Don't Save)
    /// brings the key's saved view back: the keys already here by id take the file's cameras,
    /// as the live camera does. Camera moves are still never undone.
    @Test func reopeningTheOpenFileBringsItsKeysCameras() throws {
        var timeline = Timeline()
        timeline.addKey(SceneModelTests.edited, at: 0)
        let contents = try SceneFile.contents(from: SceneFile.data(for: SceneModel(), timeline: timeline))
        let open = {
            undoManager.asOneEvent {
                state.load(contents.scene, mixer: contents.mixer, timeline: contents.timeline, from: nil,
                           actionName: "Open Scene", countsAsSaved: true)
            }
        }
        open()
        let saved = state.timeline.sceneAtKey(0).camera
        state.scene.camera.dolly(by: 0.5)  // on the key at 0 s: moves the key's camera
        state.commitMovingCamera()
        #expect(state.timeline.sceneAtKey(0).camera != saved)
        setScale(2.2)  // an edit the reopen throws away
        open()
        #expect(state.timeline.sceneAtKey(0).camera == saved)
        #expect(state.timeline == contents.timeline && state.hasUnsavedChanges == false)
        // Undoing the reopen brings the edit back but not the orbit.
        undoManager.undo()
        #expect(state.timeline.sceneAtKey(0).fractal.scale == 2.2)
        #expect(state.timeline.sceneAtKey(0).camera == saved)
    }

    // MARK: Playback

    /// The time comes from the clock: two seconds after Play from 1 s is 3 s; with Loop it wraps.
    @Test func playbackTimeFollowsTheClock() throws {
        twoKeys()
        state.currentTime = 1
        state.loops = true
        state.play()
        let start = try #require(state.playback).startInstant
        #expect(abs(state.time(at: start.advanced(by: .seconds(2))) - 3) < 1e-9)
        #expect(abs(state.time(at: start.advanced(by: .seconds(11))) - 2) < 1e-9)  // 12 s wraps to 2 in a 10 s timeline
        state.setLoops(false)
        #expect(state.time(at: ContinuousClock.now.advanced(by: .seconds(60))) == state.timeline.length)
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
        try withLanes(open: []) {
            twoKeys()  // at 4 s: a Camera key and a Shape key
            state.selectedRow = .lane(.shape)
            let shapeKey = try #require(state.timeline.moments(in: Lane.shape.tracks).last)
            #expect(state.keyAtCursor == shapeKey && state.selectedKeyRow == .lane(.shape))
            undoManager.asOneEvent { state.deleteSelectedKey() }
            #expect(state.timeline.track(.camera).keys.map(\.time) == [0, 4])
            #expect(state.timeline.track(.shape).keys.map(\.time) == [0])
            #expect(state.selectedKeyRow == .allKeys && state.selectedRow == .allKeys)  // no Shape key left here
            undoManager.undo()
            #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 4])
            state.currentTime = 0
            #expect(state.selectedRow == .allKeys)
        }
    }

    /// Dragging a lane's key keeps it selected and moves only that lane.
    @Test func movingALaneKeyKeepsItSelected() throws {
        try withLanes(open: []) {
            twoKeys()
            state.selectedRow = .lane(.shape)
            let id = try #require(state.timeline.moments(in: Lane.shape.tracks).last?.id)
            undoManager.asOneEvent { state.retimeKey(id: id, in: .lane(.shape), to: 6) }
            #expect(state.currentTime == 6 && state.selectedRow == .lane(.shape))
            #expect(state.timeline.track(.camera).keys.map(\.time) == [0, 4])
            #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 6])
        }
    }

    @Test func aLanesPlusAndClearAreUndoable() {
        twoKeys()
        state.currentTime = 2
        let picture = state.scene
        undoManager.asOneEvent { state.addKey(in: .lane(.look)) }
        #expect(undoManager.undoActionName == "Add Look Key")
        #expect(state.timeline.track(.lens).keys.map(\.time) == [0, 2])
        #expect(state.timeline.track(.camera).keys.map(\.time) == [0, 4])
        undoManager.undo()
        #expect(state.timeline.track(.lens).keys.map(\.time) == [0])
        undoManager.asOneEvent { state.clear(.lane(.camera)) }
        #expect(state.timeline.track(.camera).keys.isEmpty)
        #expect(state.scene == picture)  // the view at the cursor became the live camera
        undoManager.undo()
        #expect(state.timeline.track(.camera).keys.map(\.time) == [0, 4])
    }

    // MARK: Track rows (step 40a)

    /// Shows the lanes with `open` opened for the test; `state` uses an isolated preferences suite
    /// so real app preferences are never touched.
    private func withLanes(open: Set<Lane>, _ body: () throws -> Void) rethrows {
        state.timelineView.showsLanes = true
        state.timelineView.openLanes = open
        try body()
    }

    /// A track row's key is selected on its own: Delete Key removes only that track's key, not
    /// the other track's in the same lane.
    @Test func theSelectedTracksKeyIsTheOneDeleted() throws {
        try withLanes(open: [.shape]) {
            twoKeys()  // at 4 s: a Camera key and a Shape key
            undoManager.asOneEvent { state.addKey(in: .lane(.shape)) }  // and a Placement key
            state.selectedRow = .track(.placement)
            let key = try #require(state.timeline.track(.placement).keys.last)
            #expect(state.selectedKeyRow == .track(.placement) && state.keyAtCursor?.time == key.time)
            undoManager.asOneEvent { state.deleteSelectedKey() }
            #expect(state.timeline.track(.placement).keys.map(\.time) == [0])
            #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 4])
            #expect(state.selectedRow == .allKeys)  // no Placement key left here
        }
    }

    /// Closing the lane (or folding every lane away) never leaves a hidden track's key selected.
    @Test func closingTheLaneDropsATracksSelection() {
        withLanes(open: [.shape]) {
            twoKeys()
            state.selectedRow = .track(.shape)
            #expect(state.selectedKeyRow == .track(.shape))
            state.timelineView.openLanes = []
            #expect(state.selectedRow == .allKeys && state.selectedKeyRow == .allKeys)
            state.timelineView.openLanes = [.shape]
            state.selectedRow = .track(.shape)
            state.timelineView.showsLanes = false
            #expect(state.selectedKeyRow == .allKeys)
        }
    }

    /// Changing remembered layout choices on a test `AppState` writes only to its injected suite,
    /// leaving `UserDefaults.standard` untouched.
    @Test func testPreferencesStayIsolatedFromStandardUserDefaults() {
        let beforeTab = UserDefaults.standard.object(forKey: "inspectorTab") as? String
        let beforeLanes = UserDefaults.standard.object(forKey: "showsTimelineLanes") as? Bool
        let injected = UserDefaults.ephemeral()
        let isolated = AppState.forTests(userDefaults: injected)
        isolated.workspace.inspectorTab = .camera
        isolated.timelineView.showsLanes = false
        #expect(injected.string(forKey: "inspectorTab") == InspectorTab.camera.rawValue)
        #expect(injected.object(forKey: "showsTimelineLanes") as? Bool == false)
        #expect((UserDefaults.standard.object(forKey: "inspectorTab") as? String) == beforeTab)
        #expect((UserDefaults.standard.object(forKey: "showsTimelineLanes") as? Bool) == beforeLanes)
    }

    @Test func aTracksPlusAndClearAreUndoable() {
        withLanes(open: [.light]) {
            twoKeys()
            state.currentTime = 2
            undoManager.asOneEvent { state.addKey(in: .track(.sky)) }
            #expect(undoManager.undoActionName == "Add Sky Key")
            #expect(state.timeline.track(.sky).keys.map(\.time) == [0, 2])
            #expect(state.timeline.track(.lights).keys.map(\.time) == [0])
            undoManager.asOneEvent { state.clear(.track(.sky)) }
            #expect(undoManager.undoActionName == "Clear Sky Track")
            #expect(state.timeline.track(.sky).keys.isEmpty && state.timeline.track(.lights).keys.count == 1)
            undoManager.undo()
            #expect(state.timeline.track(.sky).keys.map(\.time) == [0, 2])
        }
    }

    /// Turns go on a Placement track's key, not on the Shape track's (the fractal can't turn).
    @Test func aPlacementTracksKeyTakesTurns() throws {
        try withLanes(open: [.shape]) {
            twoKeys()
            undoManager.asOneEvent { state.addKey(in: .lane(.shape)) }
            state.currentTime = 0
            state.selectedRow = .track(.shape)
            #expect(state.canSetTurns == false)
            state.selectedRow = .track(.placement)
            #expect(state.canSetTurns)
            let id = try #require(state.keyAtCursor?.id)
            undoManager.asOneEvent { state.setTurns(1, ofKey: id, in: .track(.placement)) }
            #expect(state.turnsAtCursor == 1 && state.timeline.track(.placement).keys[0].turns == 1)
            #expect(state.timeline.track(.camera).keys[0].turns == 0)
        }
    }

    /// Undo used to leave playback on over the timeline it had just emptied: Space and Pause
    /// did nothing (`canPlay` was false), and the picture stayed in preview.
    @Test func undoWhilePlayingStopsPlayback() {
        undoManager.asOneEvent { state.applyQuickLoop(.turntable360) }
        state.play()
        #expect(state.isPlaying)
        undoManager.undo()
        #expect(state.timeline.isEmpty)
        #expect(state.isPlaying == false)
    }
}
