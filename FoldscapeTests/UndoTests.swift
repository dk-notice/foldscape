import AppKit
import Testing
@testable import Foldscape

/// Undo of fractal edits through AppState.
///
/// In the app the undo manager groups whatever is registered during one mouse or key event,
/// and the run loop closes the group when the event ends. Tests don't run the event loop, so
/// automatic grouping is off and `UndoManager.asOneEvent` opens and closes the group itself. Only calls
/// that should record a step go through it: a registration outside a group throws, so a
/// call that records a step by mistake fails the test loudly.
@Suite(.tags(.model))
@MainActor
struct UndoTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    private func withScale(_ scale: Double) -> Fractal {
        var fractal = state.scene.fractal
        fractal.scale = scale
        return fractal
    }

    @Test func wholeSliderDragIsOneUndoStep() {
        state.beginEditDrag()
        for scale in [2.1, 2.2, 2.3] {  // each frame of the drag
            state.set(\.fractal, to: withScale(scale), actionName: "Change Scale")
        }
        undoManager.asOneEvent { state.endEditDrag(actionName: "Change Scale") }

        #expect(undoManager.undoActionName == "Change Scale")
        undoManager.undo()
        #expect(state.scene.fractal == Fractal())
        #expect(undoManager.canUndo == false)

        undoManager.redo()
        #expect(state.scene.fractal.scale == 2.3)
        #expect(undoManager.canRedo == false)
    }

    /// Picking a symmetry changes planes, fold passes and centre in one step; editing a plane
    /// afterwards is its own step, as before.
    @Test func pickingASymmetryIsOneUndoStep() {
        undoManager.asOneEvent {
            state.set(\.fractal, to: state.scene.fractal.withSymmetry(.icosahedral, centreAt: .face),
                             actionName: "Set Icosahedral Symmetry")
        }
        #expect(state.scene.fractal.foldPasses == 5)
        undoManager.asOneEvent {
            var fractal = state.scene.fractal
            fractal.planes[0].azimuth = 30
            state.set(\.fractal, to: fractal, actionName: "Change Plane 1 Azimuth")
        }
        #expect(Symmetry.matching(state.scene.fractal) == nil)
        undoManager.undo()
        #expect(Symmetry.matching(state.scene.fractal) == .icosahedral)
        #expect(undoManager.undoActionName == "Set Icosahedral Symmetry")
        undoManager.undo()
        #expect(state.scene.fractal == Fractal())
        #expect(undoManager.canUndo == false)
    }

    /// A colour-slider drag (hue, saturation or brightness) is one step, like any slider.
    @Test func colourDragIsOneUndoStep() {
        state.beginEditDrag()
        for red in [0.2, 0.4, 0.6] {
            var material = state.scene.material
            material.planeColours[2] = [red, 0.1, 0.1]
            state.set(\.material, to: material, actionName: "Change Plane 3 Color")
        }
        undoManager.asOneEvent { state.endEditDrag(actionName: "Change Plane 3 Color") }

        #expect(undoManager.undoActionName == "Change Plane 3 Color")
        undoManager.undo()
        #expect(state.scene.material == Material())
        #expect(undoManager.canUndo == false)
        undoManager.redo()
        #expect(state.scene.material.planeColours[2] == [0.6, 0.1, 0.1])
    }

    @Test func eachTypedValueIsItsOwnStep() {
        undoManager.asOneEvent { state.set(\.fractal, to: withScale(2.5), actionName: "Change Scale") }
        undoManager.asOneEvent { state.set(\.fractal, to: withScale(1.5), actionName: "Change Scale") }
        undoManager.undo()
        #expect(state.scene.fractal.scale == 2.5)
        undoManager.undo()
        #expect(state.scene.fractal.scale == Fractal().scale)
    }

    @Test func undoLeavesTheCameraAlone() {
        undoManager.asOneEvent { state.set(\.fractal, to: withScale(2.5), actionName: "Change Scale") }
        state.scene.camera.orbit(yawBy: 40, pitchBy: 10)
        let moved = state.scene.camera
        undoManager.undo()
        #expect(state.scene.fractal.scale == Fractal().scale)
        #expect(state.scene.camera == moved)
    }

    @Test func dragThatEndsWhereItStartedAddsNoStep() {
        state.beginEditDrag()
        state.set(\.fractal, to: withScale(2.4), actionName: "Change Scale")
        state.set(\.fractal, to: withScale(Fractal().scale), actionName: "Change Scale")
        // An empty group has no action name; a recorded step would be "Change Scale".
        undoManager.asOneEvent { state.endEditDrag(actionName: "Change Scale") }
        #expect(undoManager.undoActionName == "")
    }

    @Test func addingAndRemovingPlanesUndoes() {
        var added = state.scene.fractal
        added.planes.append(FoldPlane.added)
        undoManager.asOneEvent { state.set(\.fractal, to: added, actionName: "Add Plane") }
        var removed = state.scene.fractal
        removed.planes.remove(at: 0)
        undoManager.asOneEvent { state.set(\.fractal, to: removed, actionName: "Remove Plane") }
        let count = Fractal().planes.count
        #expect(state.scene.fractal.planes.count == count)

        undoManager.undo()
        #expect(state.scene.fractal.planes.count == count + 1)
        undoManager.undo()
        #expect(state.scene.fractal == Fractal())
        undoManager.redo()
        #expect(state.scene.fractal.planes.last == FoldPlane.added)
    }

    /// Opening a file or choosing a preset is one undo step for the shape and the current
    /// file; the camera stays.
    @Test func loadingASceneUndoesShapeAndFile() {
        let loaded = SceneModelTests.edited
        let url = URL(filePath: "/nowhere/B.json")
        undoManager.asOneEvent { state.load(loaded, from: url, actionName: "Open Scene") }
        #expect(state.scene == loaded)
        #expect(state.fileURL == url)
        undoManager.undo()
        #expect(state.scene.fractal == Fractal())
        #expect(state.scene.lighting == Lighting())
        #expect(state.scene.material == Material())
        #expect(state.scene.camera == loaded.camera)
        #expect(state.fileURL == nil)
        undoManager.redo()
        #expect(state.scene.fractal == loaded.fractal)
        #expect(state.scene.lighting == loaded.lighting)
        #expect(state.scene.material == loaded.material)
        #expect(state.fileURL == url)
    }

    /// Light edits are undoable like fractal edits: a whole slider drag is one step.
    @Test func lightDragIsOneUndoStep() {
        state.beginEditDrag()
        for elevation in [30.0, 40, 50] {
            var lighting = state.scene.lighting
            lighting.sunElevation = elevation
            state.set(\.lighting, to: lighting, actionName: "Change Sun elevation")
        }
        undoManager.asOneEvent { state.endEditDrag(actionName: "Change Sun elevation") }
        #expect(undoManager.undoActionName == "Change Sun elevation")
        undoManager.undo()
        #expect(state.scene.lighting == Lighting())
        #expect(undoManager.canUndo == false)
        undoManager.redo()
        #expect(state.scene.lighting.sunElevation == 50)
    }

    /// Switching to the gradient and applying a named set are one step each.
    @Test func gradientSetIsOneUndoStep() {
        undoManager.asOneEvent {
            var material = state.scene.material
            material.gradientAmount = 1
            state.set(\.material, to: material, actionName: "Change Coloring")
        }
        undoManager.asOneEvent {
            var material = state.scene.material
            material.applyGradient(GradientSet.kaleido.colours)
            state.set(\.material, to: material, actionName: "Kaleido Gradient")
        }
        #expect(state.scene.material.gradientCount == 5)
        #expect(undoManager.undoActionName == "Kaleido Gradient")
        undoManager.undo()
        #expect(state.scene.material.gradientColours == Material.defaultGradientColours)
        #expect(state.scene.material.gradientAmount == 1)
        undoManager.undo()
        #expect(state.scene.material == Material())
        #expect(undoManager.canUndo == false)
    }

    /// Reversing, moving, and removing a gradient stop are one undo step each and restore paired
    /// finishes and emissions cleanly.
    @Test func gradientStopToolsAreOneUndoStep() {
        undoManager.asOneEvent {
            var material = state.scene.material
            material.applyGradientSet(.basaltGold)
            material.gradientEmissions[2] = 4.0
            state.set(\.material, to: material, actionName: "Basalt & Gold Gradient")
        }
        let afterSet = state.scene.material

        undoManager.asOneEvent {
            var material = state.scene.material
            _ = material.moveGradientStop(from: 2, by: -1)
            state.set(\.material, to: material, actionName: "Move Gradient Color Left")
        }
        #expect(state.scene.material.gradientEmissions[1] == 4.0)
        #expect(state.scene.material.gradientFinishes[1].metal == 1)

        undoManager.asOneEvent {
            var material = state.scene.material
            _ = material.removeGradientStop(at: 1)
            state.set(\.material, to: material, actionName: "Remove Gradient Color 2")
        }
        #expect(state.scene.material.gradientCount == 3)

        undoManager.asOneEvent {
            var material = state.scene.material
            material.reverseGradient()
            state.set(\.material, to: material, actionName: "Reverse Gradient")
        }
        #expect(state.scene.material.gradientCount == 3)
        #expect(state.scene.material.gradientEmissions[1] == 0)

        undoManager.undo()
        #expect(state.scene.material.gradientCount == 3)

        undoManager.undo()
        #expect(state.scene.material.gradientCount == 4)
        #expect(state.scene.material.gradientEmissions[1] == 4.0)

        undoManager.undo()
        #expect(state.scene.material == afterSet)
    }

    @Test func lensDragIsOneUndoStepAndKeepsTheCamera() {
        state.beginEditDrag()
        for aperture in [0.01, 0.02, 0.03] {
            var lens = state.scene.lens
            lens.aperture = aperture
            state.set(\.lens, to: lens, actionName: "Change Aperture")
        }
        undoManager.asOneEvent { state.endEditDrag(actionName: "Change Aperture") }
        state.scene.camera.dolly(by: 0.5)
        undoManager.undo()
        #expect(state.scene.lens == Lens())
        #expect(state.scene.camera.distance == OrbitCamera().distance * 0.5)
        undoManager.redo()
        #expect(state.scene.lens.aperture == 0.03)
    }

    @Test func postDragIsOneUndoStep() {
        state.beginEditDrag()
        for exposure in [0.5, 1.0, 1.5] {
            var post = state.scene.post
            post.exposure = exposure
            state.set(\.post, to: post, actionName: "Change Exposure")
        }
        undoManager.asOneEvent { state.endEditDrag(actionName: "Change Exposure") }
        #expect(undoManager.undoActionName == "Change Exposure")
        undoManager.undo()
        #expect(state.scene.post == Post())
        undoManager.redo()
        #expect(state.scene.post.exposure == 1.5)
    }

    /// An accessibility menu press has no event group: the load must still be one step that
    /// restores both the shape and the file.
    @Test func loadOutsideAnEventIsStillOneStep() {
        let url = URL(filePath: "/nowhere/B.json")
        state.load(SceneModelTests.edited, from: url, actionName: "Open Scene")
        undoManager.undo()
        #expect(state.scene.fractal == Fractal())
        #expect(state.fileURL == nil)
    }

    // MARK: Mixer (step 12a)

    private func fillB() {
        var b = SceneModel()
        b.fractal.scale = 2.6
        undoManager.asOneEvent { state.fillMixerB(named: "B", from: b, actionName: "Put Preset in B") }
    }

    @Test func mixDragIsOneUndoStep() {
        fillB()
        state.beginEditDrag()
        for amount in [0.2, 0.4, 0.6] {
            var mixer = state.mixer
            mixer.amount = amount
            state.setMixer(mixer, actionName: "Change Mix")
        }
        undoManager.asOneEvent { state.endEditDrag(actionName: "Change Mix") }
        let a = Fractal().scale
        #expect(abs(state.shownScene.fractal.scale - (a + 0.6 * (2.6 - a))) < 1e-12)
        undoManager.undo()
        #expect(state.mixer.amount == 0 && state.mixer.b != nil)
        undoManager.undo()
        #expect(state.mixer == Mixer())
    }

    /// Keep Mix leaves the per-plane color lists as the blend made them, with each plane still
    /// pointing at the color it shows (`FoldPlane.colourSlot`): written in the planes' order
    /// instead, a Shape key elsewhere in the clip would show another plane's colors.
    @Test func keepMixLeavesThePlaneColourListsAlone() throws {
        // Six planes at both ends, in another order at B (as `MixerTests` blends them).
        var fractal = Fractal()
        fractal.planes = FoldPlane.mengerStyle
        undoManager.asOneEvent { state.set(\.fractal, to: fractal, actionName: "Six Planes") }
        var b = state.scene
        b.fractal.planes = [3, 5, 0, 4, 1, 2].map { FoldPlane.mengerStyle[$0] }
        b.material.planeColours.reverse()
        undoManager.asOneEvent { state.fillMixerB(named: "B", from: b, actionName: "Load B") }
        var mixer = state.mixer
        // Past half-way the planes show B's colors; whichever end's order the blend keeps, at one
        // of these two amounts some plane shows a color from another place in the list.
        let amount = [0.25, 0.75].first { amount in
            SceneModel.blend(state.scene, b, amount).fractal.planes.contains { $0.colourSlot != nil }
        }
        mixer.amount = try #require(amount, "the check needs planes that changed places")
        undoManager.asOneEvent { state.setMixer(mixer, actionName: "Change Mix") }
        let picture = state.shownScene
        undoManager.asOneEvent { state.keepMix() }
        #expect(state.scene.material.planeColours == picture.material.planeColours)
        #expect(state.scene.fractal.planes.map(\.colourSlot) == picture.fractal.planes.map(\.colourSlot))
    }

    /// Keep Mix changes the scene but not the picture; undo brings the mix back.
    @Test func keepMixKeepsThePicture() {
        fillB()
        var mixer = state.mixer
        mixer.amount = 0.5
        undoManager.asOneEvent { state.setMixer(mixer, actionName: "Change Mix") }
        let picture = state.shownScene
        undoManager.asOneEvent { state.keepMix() }
        #expect(state.mixer.amount == 0 && abs(state.scene.fractal.scale - (Fractal().scale + 2.6) / 2) < 1e-12)
        #expect(state.shownScene.fractal.scale == picture.fractal.scale)
        undoManager.undo()
        #expect(state.mixer.amount == 0.5 && state.scene.fractal == Fractal())
    }

    /// Swap makes B editable without changing the picture.
    @Test func swapKeepsThePicture() {
        fillB()
        var mixer = state.mixer
        mixer.amount = 0.25
        undoManager.asOneEvent { state.setMixer(mixer, actionName: "Change Mix") }
        let picture = state.shownScene
        undoManager.asOneEvent { state.swapMixerEnds() }
        #expect(state.scene.fractal.scale == 2.6 && state.mixer.amount == 0.75)
        #expect(abs(state.shownScene.fractal.scale - picture.fractal.scale) < 1e-12)
        undoManager.undo()
        #expect(state.scene.fractal == Fractal() && state.mixer.amount == 0.25)
    }

    /// A preset replaces end A and keeps B; a scene file brings its own mixer.
    @Test func presetKeepsBAndFileReplacesIt() {
        fillB()
        let b = state.mixer
        undoManager.asOneEvent { state.load(SceneModelTests.edited, from: nil, actionName: "Choose Preset") }
        #expect(state.mixer == b)
        undoManager.asOneEvent { state.load(SceneModel(), mixer: Mixer(), from: nil, actionName: "Open Scene") }
        #expect(state.mixer == Mixer())
        undoManager.undo()
        #expect(state.mixer == b)
    }

    // MARK: Undo History (step 58b)

    @Test func undoHistoryTracksEditsAndJumpsBackAndForwardInSyncWithUndoManager() {
        #expect(state.undoHistory.entries.count == 1)
        #expect(state.undoHistory.currentIndex == 0)

        let url = URL(filePath: "/nowhere/HistoryTest.foldscape")
        var loaded = SceneModel()
        loaded.fractal.scale = 2.1
        undoManager.asOneEvent { state.load(loaded, from: url, actionName: "Open Scene") }
        undoManager.asOneEvent { state.set(\.fractal, to: withScale(2.4), actionName: "Change Scale") }
        state.beginEditDrag()
        state.set(\.fractal, to: withScale(2.6), actionName: "Change Scale")
        state.set(\.fractal, to: withScale(2.7), actionName: "Change Scale")
        undoManager.asOneEvent { state.endEditDrag(actionName: "Drag Scale") }
        undoManager.asOneEvent { state.set(\.post.exposure, to: 1.25, actionName: "Change Exposure") }

        #expect(state.undoHistory.entries.map(\.actionName)
                == ["Initial Scene", "Open Scene", "Change Scale", "Drag Scale", "Change Exposure"])
        #expect(state.undoHistory.currentIndex == 4)

        // One-click jump back 3 steps to "Open Scene" keeps UndoManager and fileURL aligned.
        state.jumpToUndoHistory(index: 1)
        #expect(state.undoHistory.currentIndex == 1)
        #expect(state.scene.fractal.scale == 2.1)
        #expect(state.scene.post.exposure == Post().exposure)
        #expect(state.fileURL == url)
        #expect(undoManager.canUndo && undoManager.canRedo)

        // Jump all the way back to Initial Scene restores nil fileURL too.
        state.jumpToUndoHistory(index: 0)
        #expect(state.undoHistory.currentIndex == 0)
        #expect(state.scene.fractal == Fractal())
        #expect(state.fileURL == nil)
        #expect(undoManager.canUndo == false && undoManager.canRedo)

        // Jump forward to index 3, then plain Undo (⌘Z) steps back to index 2.
        state.jumpToUndoHistory(index: 3)
        #expect(state.undoHistory.currentIndex == 3)
        #expect(state.scene.fractal.scale == 2.7)
        #expect(state.fileURL == url)
        undoManager.undo()
        #expect(state.undoHistory.currentIndex == 2)
        #expect(state.scene.fractal.scale == 2.4)

        // A new edit from the middle trims undone future states just like UndoManager.
        undoManager.asOneEvent { state.set(\.post.vignette, to: 0.8, actionName: "Change Vignette") }
        #expect(state.undoHistory.entries.map(\.actionName)
                == ["Initial Scene", "Open Scene", "Change Scale", "Change Vignette"])
        #expect(state.undoHistory.currentIndex == 3)
        #expect(undoManager.canRedo == false)

        // A fileURL-only load (same scene at a new URL) still pushes one synced history step.
        let copyURL = URL(filePath: "/nowhere/Copy.foldscape")
        let sameScene = state.scene
        undoManager.asOneEvent { state.load(sameScene, from: copyURL, actionName: "Open Copy") }
        #expect(state.undoHistory.entries.count == 5)
        #expect(state.undoHistory.currentIndex == 4)
        #expect(state.fileURL == copyURL)
        state.jumpToUndoHistory(index: 3)
        #expect(state.undoHistory.currentIndex == 3)
        #expect(state.fileURL == url)
        #expect(undoManager.canRedo)

        // Jumping while a slider drag is active discards the uncommitted drag before stepping so
        // Redo brings back the real committed state (scale 2.4), never the dirty drag value (2.9).
        state.beginEditDrag()
        state.set(\.fractal, to: withScale(2.9), actionName: "Change Scale")
        state.jumpToUndoHistory(index: 2)
        #expect(state.isEditingDrag == false)
        #expect(state.undoHistory.currentIndex == 2)
        #expect(undoManager.canRedo)
        state.jumpToUndoHistory(index: 3)
        #expect(state.scene.fractal.scale == 2.4)
        #expect(state.scene.post.vignette == 0.8)
    }

    @Test func undoHistoryRecordsOneRowPerUndoGroupWhenTwoEditsShareAnEvent() {
        undoManager.asOneEvent {
            state.set(\.fractal, to: withScale(2.2), actionName: "First")
            state.set(\.post.exposure, to: 0.75, actionName: "Second")
        }
        #expect(state.undoHistory.entries.count == 2)
        #expect(state.undoHistory.currentIndex == 1)

        undoManager.undo()
        #expect(state.undoHistory.currentIndex == 0)
        #expect(state.scene.fractal == Fractal())
        #expect(state.scene.post.exposure == Post().exposure)
        #expect(undoManager.canUndo == false)
    }

    /// Undo while a light or the fractal is being dragged in the picture: letting go afterwards must
    /// not write the lighting or placement from before the undo back, which would also clear Redo.
    @Test(arguments: [false, true])
    func undoDuringAPictureDragStaysUndone(fromHistory: Bool) {
        let start = state.scene
        undoManager.asOneEvent {
            state.set(\.lighting.sunColour, to: [1, 0.2, 0.1], actionName: "Change Sun Color")
            state.set(\.placement.size, to: 1.5, actionName: "Change Size")
        }
        state.moveLight(.sun, right: 20, up: 5, fromBehind: false)
        state.turnFractal(right: 10, up: 0)
        if fromHistory { state.jumpToUndoHistory(index: 0) } else { undoManager.undo() }
        // Mouse-up. Outside a group on purpose: a step recorded here would fail the test.
        state.commitMovingLight()
        state.commitMovingPlacement()
        #expect(state.scene.lighting == start.lighting)
        #expect(state.scene.placement == start.placement)
        #expect(undoManager.canRedo)
        undoManager.redo()
        #expect(state.scene.lighting.sunColour == [1, 0.2, 0.1])
    }

    /// Undo with the mouse button still down in the picture, then moving on: the rest of that drag
    /// moves nothing and letting go records nothing. The next press drags again.
    @Test(arguments: [MoveTarget.light, .fractal])
    func movingOnAfterAnUndoMidDragStaysUndone(target: MoveTarget) throws {
        let start = state.scene
        let view = ViewportView(state: state)
        view.frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        func mouse(_ type: NSEvent.EventType, x: Double) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: type, location: CGPoint(x: x, y: 100), modifierFlags: [], timestamp: 0,
                                            windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }
        func isAtStart() -> Bool {
            state.scene.lighting == start.lighting && state.scene.placement == start.placement
        }
        undoManager.asOneEvent {
            state.set(\.lighting.sunBrightness, to: 1.75, actionName: "Change Brightness")
            state.set(\.placement.size, to: 1.5, actionName: "Change Size")
        }
        state.moveTarget = target
        view.mouseDown(with: try mouse(.leftMouseDown, x: 100))
        view.mouseDragged(with: try mouse(.leftMouseDragged, x: 130))
        #expect(state.movingLighting != nil || state.movingPlacement != nil, "the drag moves something")
        undoManager.undo()
        view.mouseDragged(with: try mouse(.leftMouseDragged, x: 160))
        #expect(isAtStart())
        view.mouseUp(with: try mouse(.leftMouseUp, x: 160))
        #expect(isAtStart())
        #expect(undoManager.canRedo)

        view.mouseDown(with: try mouse(.leftMouseDown, x: 100))
        view.mouseDragged(with: try mouse(.leftMouseDragged, x: 130))
        #expect(!isAtStart())
        undoManager.asOneEvent { state.commitMovingLight(); state.commitMovingPlacement() }
    }

    /// A color popover closed by a press on an inspector slider: the slider's drag stays its own
    /// single undo step.
    @Test func aClosingPopoverEndsOnlyTheDragItStarted() {
        func onDrag(_ name: String) -> (Bool) -> Void {
            { [state] began in began ? state.beginEditDrag() : state.endEditDrag(actionName: name) }
        }
        let popover = OwnDrag()
        let wheel = popover.tracking(onDrag("Change Sun Color"))
        wheel(true)
        state.set(\.lighting.sunColour, to: [1, 0.2, 0.1], actionName: "Change Sun Color")
        undoManager.asOneEvent { wheel(false) }

        state.beginEditDrag()
        state.set(\.post.vignette, to: 0.3, actionName: "Change Vignette")
        popover.endIfOpen()
        wheel(false)  // a late report
        #expect(state.isEditingDrag)
        state.set(\.post.vignette, to: 0.6, actionName: "Change Vignette")
        undoManager.asOneEvent { state.endEditDrag(actionName: "Change Vignette") }
        #expect(state.undoHistory.entries.map(\.actionName) == ["Initial Scene", "Change Sun Color", "Change Vignette"])

        // Closed while its own slider is held, the popover does end that drag.
        wheel(true)
        state.set(\.lighting.sunColour, to: [0.1, 0.2, 1], actionName: "Change Sun Color")
        undoManager.asOneEvent { popover.endIfOpen() }
        #expect(!state.isEditingDrag)
        #expect(state.undoHistory.entries.count == 4)
    }
}
