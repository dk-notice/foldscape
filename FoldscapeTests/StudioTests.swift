import Foundation
import Testing
@testable import Foldscape

/// Pin Snapshot strip (`⌘B`), Mixer A/B & Timeline handoffs from snapshots, and Mixer Shuffle B.
@Suite(.tags(.model))
@MainActor
struct StudioTests {
    @Test func pinSnapshotCapturesCurrentMixAndLoadsBackInOneUndoStep() throws {
        let (state, undo) = AppState.forTestsWithUndo()

        // Simulate a saved file so we verify jumping back to a snapshot keeps `fileURL`.
        let fakeURL = URL(filePath: "/tmp/studio-test.foldscape")
        state.fileURL = fakeURL

        var sceneB = SceneModel()
        sceneB.fractal.scale = 2.1
        sceneB.lighting.colours = .warm
        state.fillMixerB(named: "Warm B", from: sceneB, actionName: "Set B")
        var mixed = state.mixer
        mixed.amount = 0.5
        state.setMixer(mixed, actionName: "Mix 50")

        let expectedShown = state.shownScene.clamped()
        #expect(state.workspace.showsPinsStrip == false)
        let pin = state.pinSnapshot()
        #expect(state.studio.snapshots.count == 1)
        #expect(state.workspace.showsPinsStrip)
        #expect(pin.name == "Pin 1")
        #expect(pin.scene == expectedShown)

        // Mutate away and enable Custom Camera, then jump back to the pinned snapshot:
        // Custom Camera must clear so the snapshot's camera shows immediately.
        state.mutate(.shape, strength: .wild, seed: 55)
        let mutatedFractal = state.scene.fractal
        #expect(mutatedFractal != expectedShown.fractal)
        state.setCustomCamera(true)
        state.moveCamera { $0.orbit(yawBy: 75, pitchBy: 15) }
        state.commitMovingCamera()
        #expect(state.usesCustomCamera)

        // A Solo belongs to the scene it was switched on in, so a pin ends it as opening a
        // scene does (it stayed on until the 2026-12-30 batch-end review).
        state.toggleSolo(.sky)
        undo.asOneEvent { state.loadSnapshot(pin) }
        #expect(state.soloedSource == nil)
        #expect(state.usesCustomCamera == false)
        #expect(state.scene.fractal == expectedShown.fractal)
        #expect(state.shownScene.camera == expectedShown.camera)
        #expect(state.mixer.amount == 0)
        #expect(state.fileURL == fakeURL)
        #expect(undo.undoActionName == "Load Snapshot")

        undo.undo()
        #expect(state.scene.fractal == mutatedFractal)
        #expect(state.mixer.amount == 0.5)
    }

    @Test func sendTwoSnapshotsToMixerAndTimelineInOneUndoStepEach() throws {
        let (state, undo) = AppState.forTestsWithUndo()

        var scene1 = SceneModel(); scene1.fractal.scale = 1.9
        var scene2 = SceneModel(); scene2.fractal.scale = 2.6; scene2.lighting.colours = .warm
        let pin1 = state.pinSnapshot(scene1)
        let pin2 = state.pinSnapshot(scene2)

        undo.asOneEvent { state.sendSnapshotsToMixer(a: pin1, b: pin2) }
        #expect(state.scene.fractal.scale == 1.9)
        #expect(state.mixer.b?.name == pin2.name)
        #expect(state.mixer.amount == 0.5)
        #expect(undo.undoActionName == "Mix Snapshots")

        undo.undo()
        #expect(state.mixer.b == nil)
        #expect(state.mixer.amount == 0)

        undo.asOneEvent { state.addSnapshotToTimeline(pin1) }
        #expect(state.workspace.showsTimeline)
        undo.asOneEvent { state.addSnapshotToTimeline(pin2) }
        let moments = state.timeline.moments(in: Track.Name.allCases)
        #expect(moments.count == 2)
        #expect(moments[0].time == 0)
        #expect(moments[1].time == 2)

        undo.undo()
        #expect(state.timeline.moments(in: Track.Name.allCases).count == 1)
    }

    @Test func shuffleBMovesZeroMixToHalfAndAvoidsRepeatingCurrentB() throws {
        let (state, undo) = AppState.forTestsWithUndo()

        var s1 = SceneModel(); s1.fractal.scale = 1.8
        var s2 = SceneModel(); s2.fractal.scale = 2.4
        state.pinSnapshot(s1, name: "First")
        state.pinSnapshot(s2, name: "Second")
        #expect(state.canShuffleMixerB)

        // When Mix was at 0 %, Shuffle B sets B and nudges Mix to 50 % in one undo step.
        var firstPick: String?
        undo.asOneEvent { firstPick = state.shuffleMixerB(seed: 10) }
        let picked1 = try #require(firstPick)
        #expect(state.mixer.b?.name == picked1)
        #expect(state.mixer.amount == 0.5)
        #expect(undo.undoActionName == "Shuffle B")

        // Next shuffle never repeats the current B, and preserves a non-zero Mix slider.
        var customMix = state.mixer
        customMix.amount = 0.75
        state.setMixer(customMix, actionName: "Custom Mix")

        var secondPick: String?
        undo.asOneEvent { secondPick = state.shuffleMixerB(seed: 10) }
        let picked2 = try #require(secondPick)
        #expect(picked2 != picked1)
        #expect(state.mixer.amount == 0.75)

        // Undoing the custom mix and first shuffle brings Mix back to 0 and B back to nil.
        undo.undo()  // undo second shuffle
        #expect(state.mixer.b?.name == picked1)
        undo.undo()  // undo custom mix
        undo.undo()  // undo first shuffle
        #expect(state.mixer.b == nil)
        #expect(state.mixer.amount == 0)
    }

    @Test func beginningSliderDragAutoPausesPlaybackAndRecordsOneUndoStep() throws {
        let (state, undo) = AppState.forTestsWithUndo()

        // Create a two-key timeline so playback can start.
        state.addKey()
        state.currentTime = 2
        state.set(\.fractal.scale, to: 2.2, actionName: "Key 2")
        state.addKey()
        state.currentTime = 0

        state.play()
        #expect(state.isPlaying)

        // Touching an inspector slider calls beginEditDrag, which auto-pauses before editing.
        state.beginEditDrag()
        #expect(state.isPlaying == false)
        let beforeScale = state.scene.fractal.scale
        state.set(\.fractal.scale, to: 1.75, actionName: "Change Scale")
        state.endEditDrag(actionName: "Change Scale")
        #expect(state.scene.fractal.scale == 1.75)

        undo.undo()
        #expect(state.scene.fractal.scale == beforeScale)
    }

    @Test func studioActionsAutoPausePlaybackBeforeReadingScene() {
        let state = AppState.forTests()
        state.addKey()
        state.currentTime = 2
        state.set(\.fractal.scale, to: 2.2, actionName: "Key 2")
        state.addKey()
        state.currentTime = 0

        state.play()
        #expect(state.isPlaying)
        state.openVariations(scope: .shape)
        #expect(state.isPlaying == false)
        #expect(state.workspace.showsVariations)

        state.play()
        #expect(state.isPlaying)
        state.mutate(.shape, strength: .gentle, seed: 7)
        #expect(state.isPlaying == false)

        state.play()
        #expect(state.isPlaying)
        state.applySymmetry(.octahedral, centreAt: .face)
        #expect(state.isPlaying == false)
        #expect(Symmetry.matching(state.scene.fractal) == .octahedral)
    }

    @Test func openAndCloseVariationsDriveDockedVaryTabAndRestorePriorDrawerState() {
        let state = AppState.forTests()
        state.workspace.setCompactWindow(false)

        // When the drawer is closed (Edit mode), openVariations opens it to Vary and closeVariations closes it again.
        state.workspace.applyWorkspaceMode(.edit)
        #expect(state.workspace.showsStudioBrowser == false)
        #expect(state.workspace.showsVariations == false)

        state.openVariations(scope: .surface)
        #expect(state.workspace.showsStudioBrowser)
        #expect(state.workspace.studioBrowserTab == .vary)
        #expect(state.workspace.showsVariations)
        #expect(state.studio.variationsScope == .surface)

        state.closeVariations()
        #expect(state.workspace.showsVariations == false)
        #expect(state.workspace.showsStudioBrowser == false)

        // When the drawer is already open on Forms, closeVariations returns to Forms while staying open.
        state.workspace.showsStudioBrowser = true
        state.workspace.studioBrowserTab = .forms
        state.openVariations(scope: .light)
        #expect(state.workspace.showsStudioBrowser && state.workspace.studioBrowserTab == .vary)
        state.closeVariations()
        #expect(state.workspace.showsStudioBrowser && state.workspace.studioBrowserTab == .forms && !state.workspace.showsVariations)

        // On compact windows (< 1050 pt), opening Variations closes Inspector so the canvas keeps room,
        // and closing Variations restores the Inspector again.
        state.workspace.setCompactWindow(true)
        state.workspace.showsInspector = true
        #expect(state.workspace.showsStudioBrowser == false)
        state.openVariations(scope: .shape)
        #expect(state.workspace.showsStudioBrowser && state.workspace.studioBrowserTab == .vary)
        #expect(state.workspace.showsInspector == false)
        state.closeVariations()
        #expect(state.workspace.showsStudioBrowser == false && state.workspace.showsVariations == false)
        #expect(state.workspace.showsInspector)

        // On wide windows, opening Variations doesn't hide the Inspector; if the user hides it
        // manually while Variations is open, closing Variations must not unexpectedly reopen it.
        state.workspace.setCompactWindow(false)
        state.workspace.applyWorkspaceMode(.edit)
        #expect(state.workspace.showsInspector && !state.workspace.showsStudioBrowser)
        state.openVariations(scope: .shape)
        #expect(state.workspace.showsInspector && state.workspace.showsVariations)
        state.workspace.showsInspector = false
        state.closeVariations()
        #expect(state.workspace.showsInspector == false && state.workspace.showsStudioBrowser == false)

        // Switching workspace mode or tabs manually clears stale pre-Variations drawer state so
        // a later closeVariations() returns to Presets instead of unexpectedly closing the drawer.
        state.workspace.setCompactWindow(false)
        state.workspace.applyWorkspaceMode(.edit)
        state.openVariations(scope: .shape)
        state.workspace.applyWorkspaceMode(.explore)
        state.workspace.studioBrowserTab = .vary
        state.closeVariations()
        #expect(state.workspace.showsStudioBrowser && state.workspace.studioBrowserTab == .presets)
    }

    @Test func addAllSnapshotsToTimelineAppendsAllPinsInOneUndoStep() throws {
        let (state, undo) = AppState.forTestsWithUndo()

        var s1 = SceneModel(); s1.fractal.scale = 1.7
        var s2 = SceneModel(); s2.fractal.scale = 2.1
        var s3 = SceneModel(); s3.fractal.scale = 2.5
        state.pinSnapshot(s1)
        state.pinSnapshot(s2)
        state.pinSnapshot(s3)

        undo.asOneEvent { state.addAllSnapshotsToTimeline() }
        #expect(state.workspace.showsTimeline)
        let moments = state.timeline.moments(in: Track.Name.allCases)
        #expect(moments.count == 3)
        #expect(moments.map(\.time) == [0, 2, 4])
        #expect(undo.undoActionName == "Add Snapshots to Timeline")

        undo.undo()
        #expect(state.timeline.isEmpty)
    }

    @Test func pinsStripAutoOpensOnPinAndAutoHidesWhenEmpty() {
        let state = AppState.forTests()
        #expect(state.workspace.showsPinsStrip == false)

        let p1 = state.pinSnapshot(SceneModel(), name: "Pin 1")
        #expect(state.workspace.showsPinsStrip)

        // Hiding the strip keeps the pins; pinning another snapshot re-opens it automatically.
        state.workspace.showsPinsStrip = false
        #expect(state.studio.snapshots.count == 1)
        let p2 = state.pinSnapshot(SceneModel(), name: "Pin 2")
        #expect(state.workspace.showsPinsStrip)
        #expect(state.studio.snapshots.count == 2)

        // Removing one pin keeps the strip open; removing the last pin auto-hides it.
        state.removeSnapshot(id: p1.id)
        #expect(state.workspace.showsPinsStrip)
        state.removeSnapshot(id: p2.id)
        #expect(state.studio.snapshots.isEmpty)
        #expect(state.workspace.showsPinsStrip == false)

        // Clearing snapshots also auto-hides the strip.
        state.pinSnapshot(SceneModel())
        #expect(state.workspace.showsPinsStrip)
        state.clearSnapshots()
        #expect(state.workspace.showsPinsStrip == false)
    }

    /// Review item 9: `beginEditDrag()` synchronously captures `dragStartScene` before the first
    /// slider tick mutates `state.scene`, and `formsBaseScene` returns that frozen pre-drag scene
    /// without evaluating `live` until `endEditDrag(actionName:)` finishes the drag.
    @Test func formsBaseSceneFreezesDuringInspectorSliderDrag() {
        let state = AppState.forTests()
        let initial = state.scene
        #expect(state.dragStartScene == nil)

        // Mirrors SliderBar's synchronous first drag tick: beginEditDrag(), then immediate mutation.
        state.beginEditDrag()
        state.scene.fractal.scale = 2.0
        #expect(state.isEditingDrag == true)
        #expect(state.dragStartScene == initial)

        var evaluatedLive = false
        let duringDrag = StudioBrowser.formsBaseScene(
            live: {
                evaluatedLive = true
                return state.scene
            }(),
            frozen: state.dragStartScene,
            isEditingDrag: state.isEditingDrag
        )
        #expect(duringDrag == initial)
        #expect(evaluatedLive == false, "Forms must not read state.scene while an Inspector drag is active")

        state.endEditDrag(actionName: "Scale")
        #expect(state.isEditingDrag == false)
        #expect(state.dragStartScene == nil)

        let afterDrag = StudioBrowser.formsBaseScene(
            live: {
                evaluatedLive = true
                return state.scene
            }(),
            frozen: state.dragStartScene,
            isEditingDrag: state.isEditingDrag
        )
        #expect(afterDrag == state.scene)
        #expect(afterDrag.fractal.scale == 2.0)
        #expect(evaluatedLive == true)
    }

    /// The outside review's #28: Vary's center tile froze on the scene after a drag's first
    /// movement. A slider's first movement follows `beginEditDrag()` in the same turn, so the
    /// base must be the one kept there, with the mixer blend as it was.
    @Test func varyBaseIsTheSceneAndMixerFromBeforeADrag() {
        let state = AppState.forTests()
        var sceneB = state.scene
        sceneB.fractal.scale = 2.4
        state.fillMixerB(named: "B", from: sceneB, actionName: "Fill B")
        var mixer = state.mixer
        mixer.amount = 0.5
        state.setMixer(mixer, actionName: "Mix")
        let before = StudioVaryView.base(of: state)
        #expect(before.scene == state.scene)
        #expect(before.mixer?.amount == 0.5)

        state.beginEditDrag()
        state.scene.fractal.scale = 2.0
        let during = StudioVaryView.base(of: state)
        #expect(during.scene == before.scene, "the scene from before the drag's first movement")
        #expect(during.mixer == before.mixer, "and the mixer blend as it was")

        state.endEditDrag(actionName: "Scale")
        #expect(StudioVaryView.base(of: state).scene.fractal.scale == 2.0)
    }

    @Test func presetMatchesIgnoresCameraButClearsWhenAnySceneSettingChanges() {
        let (state, undo) = AppState.forTestsWithUndo()

        var preset = SceneModel()
        preset.fractal.scale = 2.35
        preset.lighting.sunBrightness = 1.8
        preset.ground.isShown = true

        undo.asOneEvent { state.load(preset, from: nil, actionName: "Choose Preset") }
        #expect(StudioBrowser.presetMatches(preset, scene: state.scene))

        // Orbiting and zooming must keep the active preset highlighted.
        state.scene.camera.orbit(yawBy: 35, pitchBy: -12)
        state.scene.camera.dolly(by: 0.8)
        #expect(StudioBrowser.presetMatches(preset, scene: state.scene))

        // Editing any non-camera setting clears the highlight, and Undo brings it back.
        undo.asOneEvent { state.set(\.ground.isShown, to: false, actionName: "Hide Ground") }
        #expect(StudioBrowser.presetMatches(preset, scene: state.scene) == false)
        undo.undo()
        #expect(StudioBrowser.presetMatches(preset, scene: state.scene))
    }

    @Test func mutateAndVaryHonorAutoKeyOffBetweenKeys() {
        let (state, undo) = AppState.forTestsWithUndo()

        // Two keys on Shape and Surface at 0 s and 4 s; move cursor between keys at 2 s.
        state.addKey()
        state.currentTime = 4
        var second = state.scene
        second.fractal.scale = 2.4
        second.material.roughness = 0.35
        state.set(\.fractal, to: second.fractal, actionName: "Key 2 Shape")
        state.set(\.material, to: second.material, actionName: "Key 2 Surface")
        state.addKey()
        state.currentTime = 2
        undo.removeAllActions()

        state.autoKey = false
        let keysBefore = state.timeline.track(.shape).keys.count
        let surfaceKeysBefore = state.timeline.track(.surface).keys.count

        // Scoped Mutate between keys with Auto-Key OFF must preview without inserting a key or empty undo step.
        state.mutate(.shape, strength: .wild, seed: 42)
        #expect(state.timeline.track(.shape).keys.count == keysBefore)
        #expect(state.unkeyedPreview[.shape] != nil)
        #expect(undo.canUndo == false)

        // Picking a Variation between keys with Auto-Key OFF likewise previews without inserting a key.
        var varied = state.scene
        varied.material.roughness = 0.85
        state.applyVariation(varied, scope: .surface)
        #expect(state.timeline.track(.surface).keys.count == surfaceKeysBefore)
        #expect(state.unkeyedPreview[.surface] != nil)
        #expect(state.scene.material.roughness == 0.85)
        #expect(undo.canUndo == false)

        // A Shape variation with a camera fallback on an unkeyed Camera track while Auto-Key is OFF
        // previews both shape and live camera without pushing a camera-only undo step.
        state.clear(.track(.camera))
        undo.removeAllActions()
        var fallbackShape = state.scene
        fallbackShape.fractal.scale = 1.95
        fallbackShape.camera.distance = 8.5
        state.applyVariation(fallbackShape, scope: .shape)
        #expect(state.timeline.track(.shape).keys.count == keysBefore)
        #expect(state.liveScene.camera.distance == 8.5)
        #expect(undo.canUndo == false)

        // With Auto-Key ON, Mutate between keys inserts a keyframe as before.
        state.autoKey = true
        undo.asOneEvent { state.mutate(.shape, strength: .wild, seed: 99) }
        #expect(state.timeline.track(.shape).keys.count == keysBefore + 1)
        #expect(undo.canUndo)
    }
}
