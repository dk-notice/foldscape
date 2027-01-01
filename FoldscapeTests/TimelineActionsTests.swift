import Foundation
import Testing
@testable import Foldscape

/// Step 57a timeline usability features: 1-click Quick Loops, Close Loop, Duplicate Key, Stretch
/// Keys to Length, Auto-Key OFF preview/commit/discard, Custom Camera playback override, and Go to End.
@Suite(.tags(.model))
@MainActor
struct TimelineActionsTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    private func setScale(_ scale: Double) {
        state.setScale(scale, asOneEventIn: undoManager)
    }

    // MARK: Quick Loops

    @Test func quickLoopTurntableSpinsCameraOneFullTurnWithoutTouchingOtherTracks() {
        state.scene.camera.yaw = 30
        state.scene.camera.distance = 4.5
        let startCamera = state.scene.camera

        undoManager.asOneEvent { state.applyQuickLoop(.turntable360) }
        #expect(state.loops)
        #expect(state.currentTime == 0)
        #expect(state.timeline.track(.camera).keys.map(\.time) == [0, state.timeline.length])
        #expect(state.timeline.track(.camera).keys[0].turns == 1)
        #expect(state.timeline.track(.camera).keys[0].easing == .steady)
        #expect(state.timeline.track(.shape).keys.isEmpty)
        #expect(state.timeline.track(.surface).keys.isEmpty)

        // Halfway through the loop the camera is 180° around from the start; at the end it matches.
        let half = state.document.playingScene(at: state.timeline.length / 2).camera
        let delta = abs(remainder(half.yaw - startCamera.yaw, 360))
        #expect(abs(delta - 180) < 1e-6)
        let end = state.document.playingScene(at: state.timeline.length).camera
        #expect(end == startCamera)

        undoManager.undo()
        #expect(state.timeline.isEmpty)
    }

    @Test func quickLoopUnfold4DAndColorFlowLayerCleanlyWithTurntable() {
        undoManager.asOneEvent { state.applyQuickLoop(.turntable360) }
        undoManager.asOneEvent { state.applyQuickLoop(.unfold4D) }
        undoManager.asOneEvent { state.applyQuickLoop(.colorFlow) }

        #expect(state.timeline.track(.camera).keys.count == 2)
        #expect(state.timeline.track(.shape).keys.count == 2)
        #expect(state.timeline.track(.surface).keys.count == 2)

        let mid = state.document.playingScene(at: state.timeline.length / 2)
        #expect(mid.fractal.slice4D.isEnabled)
        #expect(abs(mid.fractal.slice4D.foldAngle - 180) < 1e-6)
        #expect(abs(mid.material.gradientOffset - 0.5) < 1e-6)
        #expect(state.timeline.track(.shape).keys[1].scene.fractal.slice4D.foldAngle == 360)
        #expect(state.timeline.track(.surface).keys[1].scene.material.gradientOffset == 1)
    }

    @Test func quickLoopMixerPingPongRequiresMixerBAndMorphsAToBAndBack() {
        #expect(state.canApplyQuickLoop(.mixerPingPong) == false)

        let sceneA = state.scene
        let sceneB = SceneModelTests.edited
        undoManager.asOneEvent { state.fillMixerB(named: "B", from: sceneB, actionName: "Load B") }
        #expect(state.canApplyQuickLoop(.mixerPingPong))

        undoManager.asOneEvent { state.applyQuickLoop(.mixerPingPong) }
        #expect(state.mixer.amount == 0)
        #expect(state.loops)
        let midTime = state.timeline.length / 2
        for track in Mixer.Channel.tracks {
            #expect(state.timeline.track(track).keys.map(\.time) == [0, midTime, state.timeline.length])
            #expect(state.timeline.track(track).keys.allSatisfy { $0.easing == .ease })
        }
        #expect(state.document.playingScene(at: 0).fractal == sceneA.fractal)
        #expect(state.document.playingScene(at: midTime).fractal == sceneB.fractal)
        #expect(state.document.playingScene(at: state.timeline.length).fractal == sceneA.fractal)

        undoManager.undo()
        #expect(state.timeline.isEmpty)
    }

    // MARK: Close Loop, Duplicate Key & Stretch Keys

    @Test func closeLoopCopiesFirstKeyOfEachKeyedTrackToTheEnd() {
        #expect(state.canCloseLoop == false)
        undoManager.asOneEvent { state.addKey(in: .lane(.shape)) }
        state.currentTime = 4
        setScale(3.2)
        #expect(state.canCloseLoop)

        undoManager.asOneEvent { state.closeLoop() }
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 4, state.timeline.length])
        #expect(state.timeline.track(.shape).keys.last?.scene == state.timeline.track(.shape).keys.first?.scene)
        #expect(state.timeline.track(.camera).keys.isEmpty)
        #expect(state.canCloseLoop == false)

        // Modifying the end key re-enables Close Loop and overwrites the end key back to Key 1.
        state.currentTime = state.timeline.length
        setScale(2.8)
        #expect(state.canCloseLoop)
        undoManager.asOneEvent { state.closeLoop() }
        #expect(state.timeline.track(.shape).keys.count == 3)
        #expect(state.timeline.track(.shape).keys.last?.scene == state.timeline.track(.shape).keys.first?.scene)

        // Camera track with a differing end key: Close Loop replaces the end camera with Key 1's
        // camera (surviving `keepingCameras(of:)`) and is undoable.
        state.currentTime = 0
        state.scene.camera.yaw = 15
        undoManager.asOneEvent { state.addKey(in: .lane(.camera)) }
        state.currentTime = state.timeline.length
        state.scene.camera.yaw = 120
        undoManager.asOneEvent { state.addKey(in: .lane(.camera)) }
        #expect(state.timeline.track(.camera).keys.last?.scene.camera.yaw == 120)
        #expect(state.canCloseLoop)
        undoManager.asOneEvent { state.closeLoop() }
        #expect(state.timeline.track(.camera).keys.last?.scene.camera.yaw == 15)
        undoManager.undo()
        #expect(state.timeline.track(.camera).keys.last?.scene.camera.yaw == 120)
    }

    /// A copy that would land within a gap of another track's key joins that key's moment, so
    /// the All keys row never has two marks closer than a gap; the nearest of the other keys
    /// counts, whichever side of the copy it is on, and a far one changes nothing.
    @Test func aDuplicatedKeyJoinsAnotherTracksKeyWithinAGap() {
        func copyTime(cameraKeysAt times: [Double]) -> Double? {
            var timeline = Timeline()
            var grown = SceneModel()
            grown.fractal.scale = 3
            timeline.setKeys([Track.Key(time: 0, scene: SceneModel()), Track.Key(time: 4, scene: grown)], of: .shape)
            timeline.setKeys(times.map { Track.Key(time: $0, scene: SceneModel()) }, of: .camera)
            return timeline.duplicateTargetTime(forMomentAt: 0, in: [.shape])
        }
        #expect(copyTime(cameraKeysAt: []) == 1)
        #expect(copyTime(cameraKeysAt: [0, 0.5, 1.5, 4]) == 1)
        #expect(copyTime(cameraKeysAt: [0, 0.5, 1.012, 2]) == 1.012)
        #expect(copyTime(cameraKeysAt: [0.005, 0.988, 3]) == 0.988)
        #expect(copyTime(cameraKeysAt: [0.5, 0.985, 1.01]) == 1.01)
    }

    @Test func duplicateKeyPlacesACopyNearbyAndRespectsMinimumGap() throws {
        undoManager.asOneEvent { state.addKey(in: .lane(.shape)) }
        state.currentTime = 4
        setScale(3.0)
        state.currentTime = 0
        state.selectedRow = .lane(.shape)

        // Duplicate 0 s with next key at 4 s -> lands at 1 s, selects the new copy.
        undoManager.asOneEvent { state.duplicateSelectedKey() }
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 1, 4])
        #expect(state.currentTime == 1)
        #expect(state.selectedKeyRow == .lane(.shape))
        #expect(state.timeline.track(.shape).keys[1].scene == state.timeline.track(.shape).keys[0].scene)

        // Duplicate a key right at the end (`length`) -> falls back before it.
        state.currentTime = state.timeline.length
        setScale(2.5)
        state.selectedRow = .lane(.shape)
        undoManager.asOneEvent { state.duplicateSelectedKey() }
        #expect(state.timeline.track(.shape).keys.count == 5)
        let lastTwo = state.timeline.track(.shape).keys.suffix(2)
        let firstOfLastTwo = try #require(lastTwo.first)
        let lastKey = try #require(lastTwo.last)
        #expect(lastKey.time == state.timeline.length)
        #expect(firstOfLastTwo.time == state.timeline.length - 1)
        #expect(firstOfLastTwo.scene == lastKey.scene)

        undoManager.undo()
        #expect(state.timeline.track(.shape).keys.count == 4)
    }

    @Test func stretchKeysToLengthProportionallyFillsTheClip() {
        undoManager.asOneEvent { state.setTimelineLength(12) }
        state.currentTime = 2
        undoManager.asOneEvent { state.addKey(in: .lane(.shape)) }
        state.currentTime = 4
        setScale(2.6)
        state.currentTime = 6
        setScale(3.1)
        #expect(state.canStretchKeys)

        undoManager.asOneEvent { state.stretchKeysToLength() }
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 6, 12])
        #expect(state.canStretchKeys == false)

        undoManager.undo()
        #expect(state.timeline.track(.shape).keys.map(\.time) == [2, 4, 6])
    }

    // MARK: Auto-Key OFF preview

    @Test func autoKeyOffPreviewsBetweenKeysWithoutAddingKeysUntilCommitted() {
        undoManager.asOneEvent { state.addKey(in: .lane(.shape)) }
        state.currentTime = 4
        setScale(3.0)
        state.markSaved()

        state.autoKey = false
        state.currentTime = 2
        let beforeKeys = state.timeline.track(.shape).keys.count

        // Edit a keyed track between keys: updates live preview without adding a key or dirtying doc.
        setScale(3.8)
        #expect(state.timeline.track(.shape).keys.count == beforeKeys)
        #expect(state.hasUnkeyedPreview)
        #expect(state.scene.fractal.scale == 3.8)
        #expect(state.shownScene.fractal.scale == 3.8)
        #expect(state.hasUnsavedChanges == false)

        // Editing an unkeyed track (Surface) still commits to liveScene without losing the Shape preview.
        var material = state.scene.material
        material.roughness = 0.25
        undoManager.asOneEvent { state.set(\.material, to: material, actionName: "Change Roughness") }
        #expect(state.liveScene.material.roughness == 0.25)
        #expect(state.timeline.track(.surface).keys.isEmpty)
        #expect(state.scene.fractal.scale == 3.8)

        // Clicking Add Key commits the previewed scale into a real keyframe.
        undoManager.asOneEvent { state.addKey(in: .lane(.shape)) }
        #expect(state.hasUnkeyedPreview == false)
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 2, 4])
        #expect(state.timeline.track(.shape).keys[1].scene.fractal.scale == 3.8)

        // Moving the cursor discards unkeyed preview tweaks cleanly.
        state.currentTime = 3
        setScale(2.1)
        #expect(state.hasUnkeyedPreview)
        state.currentTime = 1
        #expect(state.hasUnkeyedPreview == false)

        // Turning Auto-Key back ON clears any pending unkeyed preview so stale values never mask new keys.
        state.currentTime = 3
        setScale(2.3)
        #expect(state.hasUnkeyedPreview)
        state.autoKey = true
        #expect(state.hasUnkeyedPreview == false)
        #expect(state.scene.fractal.scale != 2.3)

        // With Auto-Key OFF, a moving camera between Camera keys does not flag unsaved changes.
        state.autoKey = false
        state.currentTime = 0
        undoManager.asOneEvent { state.addKey(in: .lane(.camera)) }
        state.currentTime = 4
        undoManager.asOneEvent { state.addKey(in: .lane(.camera)) }
        state.markSaved()
        state.currentTime = 2
        state.moveCamera { $0.yaw += 25 }
        #expect(state.hasUnsavedChanges == false)
        state.commitMovingCamera()
        #expect(state.hasUnsavedChanges == false)
        #expect(state.timeline.track(.camera).keys.count == 2)
    }

    // MARK: Custom Camera Preview Override & Go to End

    @Test func customCameraLetsUserOrbitDuringPlaybackWithoutPausingOrEditingCameraTrack() {
        undoManager.asOneEvent { state.applyQuickLoop(.turntable360) }
        state.markSaved()
        let beforeTimeline = state.timeline

        state.play()
        #expect(state.isPlaying)

        state.setCustomCamera(true)
        #expect(state.usesCustomCamera)
        #expect(state.isPlaying)

        // Orbiting and committing moves only the free preview camera — playback keeps running,
        // Camera track stays untouched, and unsaved state stays clean.
        state.moveCamera {
            $0.yaw = 145
            $0.pitch = -22
            $0.distance = 6.5
        }
        #expect(state.isPlaying)
        #expect(abs(state.shownScene.camera.yaw - 145) < 1e-6)
        #expect(state.hasUnsavedChanges == false)

        state.commitMovingCamera()
        #expect(state.isPlaying)
        #expect(state.timeline == beforeTimeline)
        #expect(state.hasUnsavedChanges == false)
        #expect(abs(state.shownScene.camera.distance - 6.5) < 1e-6)

        // Video export reads `timeline.scene(at:over:)`, which keeps the animated camera.
        let exportCam = state.timeline.scene(at: 0, over: state.liveScene).camera
        #expect(exportCam == beforeTimeline.track(.camera).keys[0].scene.camera)

        // Turning Custom Camera off snaps back to the animated camera without stopping playback.
        state.setCustomCamera(false)
        #expect(state.usesCustomCamera == false)
        #expect(state.isPlaying)
        state.pause()

        // Keep Mix while Custom Camera is on never leaks the custom camera into Camera keys.
        state.currentTime = 0
        undoManager.asOneEvent { state.fillMixerB(named: "B", from: SceneModelTests.edited, actionName: "Load B") }
        var mixer = state.mixer
        mixer.amount = 0.5
        undoManager.asOneEvent { state.setMixer(mixer, actionName: "Mix") }
        state.setCustomCamera(true)
        state.moveCamera { $0.yaw = -77 }
        state.commitMovingCamera()
        let camKeyBefore = state.timeline.track(.camera).keys[0].scene.camera
        undoManager.asOneEvent { state.keepMix() }
        #expect(state.timeline.track(.camera).keys[0].scene.camera == camKeyBefore)
    }

    @Test func goToEndJumpsToTimelineLength() {
        undoManager.asOneEvent { state.setTimelineLength(15) }
        state.currentTime = 3
        state.goToEnd()
        #expect(state.currentTime == 15)
    }

    /// Shortening the clip pulls the cursor back onto its last key: a tweak not keyed at the old
    /// moment must not come along, or the next edit there would write it into that key.
    @Test func shorteningTheLengthPastTheCursorDropsTheUnkeyedPreview() {
        setScale(2)
        undoManager.asOneEvent { state.addKey(in: .track(.shape)) }
        state.currentTime = 4
        undoManager.asOneEvent { state.addKey(in: .track(.shape)) }
        undoManager.asOneEvent { state.setTimelineLength(10) }
        state.autoKey = false
        state.currentTime = 9
        state.set(\.fractal.scale, to: 2.9, actionName: "Change Scale")
        #expect(state.hasUnkeyedPreview)

        undoManager.asOneEvent { state.setTimelineLength(4) }
        #expect(state.currentTime == 4)
        #expect(state.hasUnkeyedPreview == false)
        #expect(state.scene.fractal.scale == 2)
        undoManager.asOneEvent { state.set(\.fractal.foldPasses, to: 3, actionName: "Change Fold Passes") }
        #expect(state.timeline.track(.shape).keys[1].scene.fractal.scale == 2)
        #expect(state.timeline.track(.shape).keys[1].scene.fractal.foldPasses == 3)
    }

    // MARK: Edits while playing

    /// Plays from 0 s as if Play had been pressed two seconds ago.
    private func playingForTwoSeconds() {
        state.currentTime = 0
        state.playback = Playback(startTime: 0, startInstant: .now - .seconds(2))
    }

    /// An edit made while playing starts from the frame shown: the new key keeps the other settings
    /// as they were in that frame, not as they were where Play began.
    @Test func anEditWhilePlayingKeepsTheShownFramesOtherSettings() throws {
        setScale(2)
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        setScale(3)
        playingForTwoSeconds()
        undoManager.asOneEvent { state.change(\.fractal, actionName: "Change Fold Passes") { $0.foldPasses = 3 } }

        #expect(!state.isPlaying)
        #expect(state.currentTime >= 2 && state.currentTime < 4)
        let keys = state.timeline.track(.shape).keys
        try #require(keys.count == 3)
        #expect(keys[1].scene.fractal.foldPasses == 3)
        #expect(keys[1].scene.fractal.scale > 2.3)
        #expect(state.undoHistory.entries.last?.actionName == "Change Fold Passes")
    }

    /// The same for the lights' own commands, which change a list or a whole part.
    @Test func lightCommandsWhilePlayingStartFromTheShownFrame() throws {
        undoManager.asOneEvent { state.set(\.lighting.sunBrightness, to: 1, actionName: "Change Brightness") }
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        undoManager.asOneEvent { state.set(\.lighting.sunBrightness, to: 3, actionName: "Change Brightness") }
        let commands: [() -> Void] = [
            { state.addLight() }, { state.setFollowsCamera(.sun, true) }, { state.flipLight(.sun) },
        ]
        for command in commands {
            playingForTwoSeconds()
            undoManager.asOneEvent(command)
            let keys = state.timeline.track(.lights).keys
            try #require(keys.count == 3)
            #expect(keys[1].scene.lighting.sunBrightness > 1.5)
            undoManager.undo()
        }
    }

    /// With Custom Camera on, the picture's camera isn't the scene's: Follows camera must keep the
    /// light where the picture shows it.
    @Test(arguments: [false, true])
    func followsCameraKeepsTheLightInACustomCamerasPicture(follows: Bool) {
        undoManager.asOneEvent { state.setFollowsCamera(.sun, !follows) }
        state.setCustomCamera(true)
        state.moveCamera { $0.yaw += 70 }
        state.commitMovingCamera()
        let camera = state.shownScene.camera
        func sunInPicture() -> SIMD3<Double> { state.shownScene.lighting.sun.inView(of: camera) }
        let before = sunInPicture()
        undoManager.asOneEvent { state.setFollowsCamera(.sun, follows) }
        #expect(state.scene.lighting.sunFollowsCamera == follows)
        #expect(isClose(sunInPicture(), before))
    }

    /// The same through the inspector's own controls that change one field of a part, each
    /// reached by its binding (`InspectorCheckboxTests` checks the others' source).
    @Test func inspectorControlsWhilePlayingStartFromTheShownFrame() throws {
        undoManager.asOneEvent {
            state.set(\.fractal.scale, to: 2, actionName: "Change Scale")
            state.set(\.fractal.foldPasses, to: 4, actionName: "Change Fold Passes")
            state.set(\.lighting.skyBrightness, to: 1, actionName: "Change Sky Brightness")
            state.set(\.lighting.sunSize, to: 1, actionName: "Change Sun Size")
        }
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        undoManager.asOneEvent {
            state.set(\.fractal.scale, to: 3, actionName: "Change Scale")
            state.set(\.lighting.skyBrightness, to: 3, actionName: "Change Sky Brightness")
            state.set(\.lighting.sunSize, to: 9, actionName: "Change Sun Size")
        }
        let inspector = Inspector(state: state)
        let edits: [(Track.Name, () -> Void)] = [
            (.shape, { inspector.shapeKind.wrappedValue = .ring }),
            (.shape, { inspector.sphereRadius(\.sphereOuterRadius, actionName: "Change Radius").wrappedValue = 1.7 }),
            (.shape, { inspector.resetFractal(.folds, actionName: "Reset Folds") }),
            (.lights, { inspector.lightValue(.sun, \.brightness, actionName: "Change Sun Brightness").wrappedValue = 2.7 }),
        ]
        for (track, edit) in edits {
            playingForTwoSeconds()
            undoManager.asOneEvent(edit)
            #expect(!state.isPlaying)
            // The settings the edit didn't touch are the shown frame's.
            #expect(state.timeline.track(track).keyIndex(at: state.currentTime) != nil, "\(track) got a key")
            #expect(state.scene.fractal.scale > 2.3 && state.scene.fractal.scale < 3)
            #expect(state.scene.lighting.sunSize > 2 && state.scene.lighting.sunSize < 9)
            #expect(state.scene.lighting.skyBrightness > 1.5 && state.scene.lighting.skyBrightness < 3)
            undoManager.undo()
        }
    }

    /// A number typed in the Camera tab while playing lands on the frame playback stops at, and
    /// the camera's other values are that frame's.
    @Test func aCameraValueTypedWhilePlayingIsKept() {
        state.scene.camera.yaw = 0
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        undoManager.asOneEvent { state.scene.camera.yaw = 80 }
        let inspector = Inspector(state: state)

        playingForTwoSeconds()
        undoManager.asOneEvent { inspector.camera(\.distance).wrappedValue = 3.25 }
        #expect(!state.isPlaying)
        #expect(state.scene.camera.distance == 3.25)
        #expect(state.scene.camera.yaw > 20 && state.scene.camera.yaw < 80)
        undoManager.undo()

        playingForTwoSeconds()
        undoManager.asOneEvent { inspector.target(1).wrappedValue = 0.5 }
        #expect(state.scene.camera.target.y == 0.5)
        #expect(state.scene.camera.yaw > 20 && state.scene.camera.yaw < 80)
    }

    /// "Focus at" is about the picture's camera, which Custom Camera makes another than the scene's.
    @Test func focusAtFollowsTheCustomCamera() {
        state.scene.camera.distance = 4
        state.setCustomCamera(true)
        state.storeCustomCamera({ var camera = state.scene.camera; camera.distance = 8; return camera }())
        let lens = state.scene.lens
        #expect(Inspector(state: state).focusDistance == lens.focusDistance(cameraDistance: 8))
        state.setCustomCamera(false)
        #expect(Inspector(state: state).focusDistance == lens.focusDistance(cameraDistance: 4))
    }
}
