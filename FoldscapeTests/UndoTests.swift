import Foundation
import Testing
@testable import Foldscape

/// Undo of fractal edits through AppState.
///
/// In the app the undo manager groups whatever is registered during one mouse or key event,
/// and the run loop closes the group when the event ends. Tests don't run the event loop, so
/// automatic grouping is off and `asOneEvent` opens and closes the group itself. Only calls
/// that should record a step go through it: a registration outside a group throws, so a
/// call that records a step by mistake fails the test loudly.
@MainActor
struct UndoTests {
    // Empty preset folders in the temp folder: tests never read the user's real presets.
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
        asOneEvent { state.endEditDrag(actionName: "Change Scale") }

        #expect(undoManager.undoActionName == "Change Scale")
        undoManager.undo()
        #expect(state.scene.fractal == Fractal())
        #expect(!undoManager.canUndo)

        undoManager.redo()
        #expect(state.scene.fractal.scale == 2.3)
        #expect(!undoManager.canRedo)
    }

    /// Picking a symmetry changes planes, fold passes and centre in one step; editing a plane
    /// afterwards is its own step, as before.
    @Test func pickingASymmetryIsOneUndoStep() {
        asOneEvent {
            state.set(\.fractal, to: state.scene.fractal.withSymmetry(.icosahedral, centreAt: .face),
                             actionName: "Set Icosahedral Symmetry")
        }
        #expect(state.scene.fractal.foldPasses == 5)
        asOneEvent {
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
        #expect(!undoManager.canUndo)
    }

    /// A colour-slider drag (hue, saturation or brightness) is one step, like any slider.
    @Test func colourDragIsOneUndoStep() {
        state.beginEditDrag()
        for red in [0.2, 0.4, 0.6] {
            var material = state.scene.material
            material.planeColours[2] = [red, 0.1, 0.1]
            state.set(\.material, to: material, actionName: "Change Plane 3 Color")
        }
        asOneEvent { state.endEditDrag(actionName: "Change Plane 3 Color") }

        #expect(undoManager.undoActionName == "Change Plane 3 Color")
        undoManager.undo()
        #expect(state.scene.material == Material())
        #expect(!undoManager.canUndo)
        undoManager.redo()
        #expect(state.scene.material.planeColours[2] == [0.6, 0.1, 0.1])
    }

    @Test func eachTypedValueIsItsOwnStep() {
        asOneEvent { state.set(\.fractal, to: withScale(2.5), actionName: "Change Scale") }
        asOneEvent { state.set(\.fractal, to: withScale(1.5), actionName: "Change Scale") }
        undoManager.undo()
        #expect(state.scene.fractal.scale == 2.5)
        undoManager.undo()
        #expect(state.scene.fractal.scale == Fractal().scale)
    }

    @Test func undoLeavesTheCameraAlone() {
        asOneEvent { state.set(\.fractal, to: withScale(2.5), actionName: "Change Scale") }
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
        asOneEvent { state.endEditDrag(actionName: "Change Scale") }
        #expect(undoManager.undoActionName == "")
    }

    @Test func addingAndRemovingPlanesUndoes() {
        var added = state.scene.fractal
        added.planes.append(FoldPlane.added)
        asOneEvent { state.set(\.fractal, to: added, actionName: "Add Plane") }
        var removed = state.scene.fractal
        removed.planes.remove(at: 0)
        asOneEvent { state.set(\.fractal, to: removed, actionName: "Remove Plane") }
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
        asOneEvent { state.load(loaded, from: url, actionName: "Open Scene") }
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
        asOneEvent { state.endEditDrag(actionName: "Change Sun elevation") }
        #expect(undoManager.undoActionName == "Change Sun elevation")
        undoManager.undo()
        #expect(state.scene.lighting == Lighting())
        #expect(!undoManager.canUndo)
        undoManager.redo()
        #expect(state.scene.lighting.sunElevation == 50)
    }

    /// Switching to the gradient and applying a named set are one step each.
    @Test func gradientSetIsOneUndoStep() {
        asOneEvent {
            var material = state.scene.material
            material.gradientAmount = 1
            state.set(\.material, to: material, actionName: "Change Coloring")
        }
        asOneEvent {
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
        #expect(!undoManager.canUndo)
    }

    @Test func lensDragIsOneUndoStepAndKeepsTheCamera() {
        state.beginEditDrag()
        for aperture in [0.01, 0.02, 0.03] {
            var lens = state.scene.lens
            lens.aperture = aperture
            state.set(\.lens, to: lens, actionName: "Change Aperture")
        }
        asOneEvent { state.endEditDrag(actionName: "Change Aperture") }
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
        asOneEvent { state.endEditDrag(actionName: "Change Exposure") }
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
        asOneEvent { state.fillMixerB(named: "B", from: b, actionName: "Put Preset in B") }
    }

    @Test func mixDragIsOneUndoStep() {
        fillB()
        state.beginEditDrag()
        for amount in [0.2, 0.4, 0.6] {
            var mixer = state.mixer
            mixer.amount = amount
            state.setMixer(mixer, actionName: "Change Mix")
        }
        asOneEvent { state.endEditDrag(actionName: "Change Mix") }
        let a = Fractal().scale
        #expect(abs(state.shownScene.fractal.scale - (a + 0.6 * (2.6 - a))) < 1e-12)
        undoManager.undo()
        #expect(state.mixer.amount == 0 && state.mixer.b != nil)
        undoManager.undo()
        #expect(state.mixer == Mixer())
    }

    /// Keep Mix changes the scene but not the picture; undo brings the mix back.
    @Test func keepMixKeepsThePicture() {
        fillB()
        var mixer = state.mixer
        mixer.amount = 0.5
        asOneEvent { state.setMixer(mixer, actionName: "Change Mix") }
        let picture = state.shownScene
        asOneEvent { state.keepMix() }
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
        asOneEvent { state.setMixer(mixer, actionName: "Change Mix") }
        let picture = state.shownScene
        asOneEvent { state.swapMixerEnds() }
        #expect(state.scene.fractal.scale == 2.6 && state.mixer.amount == 0.75)
        #expect(abs(state.shownScene.fractal.scale - picture.fractal.scale) < 1e-12)
        undoManager.undo()
        #expect(state.scene.fractal == Fractal() && state.mixer.amount == 0.25)
    }

    /// A preset replaces end A and keeps B; a scene file brings its own mixer.
    @Test func presetKeepsBAndFileReplacesIt() {
        fillB()
        let b = state.mixer
        asOneEvent { state.load(SceneModelTests.edited, from: nil, actionName: "Choose Preset") }
        #expect(state.mixer == b)
        asOneEvent { state.load(SceneModel(), mixer: Mixer(), from: nil, actionName: "Open Scene") }
        #expect(state.mixer == Mixer())
        undoManager.undo()
        #expect(state.mixer == b)
    }
}
