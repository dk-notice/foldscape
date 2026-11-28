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
    let state = AppState()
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
        state.beginFractalDrag()
        for scale in [2.1, 2.2, 2.3] {  // each frame of the drag
            state.setFractal(withScale(scale), actionName: "Change Scale")
        }
        asOneEvent { state.endFractalDrag(actionName: "Change Scale") }

        #expect(undoManager.undoActionName == "Change Scale")
        undoManager.undo()
        #expect(state.scene.fractal == Fractal())
        #expect(!undoManager.canUndo)

        undoManager.redo()
        #expect(state.scene.fractal.scale == 2.3)
        #expect(!undoManager.canRedo)
    }

    @Test func eachTypedValueIsItsOwnStep() {
        asOneEvent { state.setFractal(withScale(2.5), actionName: "Change Scale") }
        asOneEvent { state.setFractal(withScale(1.5), actionName: "Change Scale") }
        undoManager.undo()
        #expect(state.scene.fractal.scale == 2.5)
        undoManager.undo()
        #expect(state.scene.fractal.scale == 2)
    }

    @Test func undoLeavesTheCameraAlone() {
        asOneEvent { state.setFractal(withScale(2.5), actionName: "Change Scale") }
        state.scene.camera.orbit(yawBy: 40, pitchBy: 10)
        let moved = state.scene.camera
        undoManager.undo()
        #expect(state.scene.fractal.scale == 2)
        #expect(state.scene.camera == moved)
    }

    @Test func dragThatEndsWhereItStartedAddsNoStep() {
        state.beginFractalDrag()
        state.setFractal(withScale(2.4), actionName: "Change Scale")
        state.setFractal(withScale(2), actionName: "Change Scale")
        // An empty group has no action name; a recorded step would be "Change Scale".
        asOneEvent { state.endFractalDrag(actionName: "Change Scale") }
        #expect(undoManager.undoActionName == "")
    }

    @Test func addingAndRemovingPlanesUndoes() {
        var added = state.scene.fractal
        added.planes.append(FoldPlane.added)
        asOneEvent { state.setFractal(added, actionName: "Add Plane") }
        var removed = state.scene.fractal
        removed.planes.remove(at: 0)
        asOneEvent { state.setFractal(removed, actionName: "Remove Plane") }
        #expect(state.scene.fractal.planes.count == 6)

        undoManager.undo()
        #expect(state.scene.fractal.planes.count == 7)
        undoManager.undo()
        #expect(state.scene.fractal == Fractal())
        undoManager.redo()
        #expect(state.scene.fractal.planes.last == FoldPlane.added)
    }
}
