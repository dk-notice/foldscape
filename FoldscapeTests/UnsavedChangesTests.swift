import Foundation
import Testing
@testable import Foldscape

/// What counts as an unsaved change (step 12c): the window's dot and "Save changes?" go by
/// `AppState.hasUnsavedChanges`. The questions themselves are alerts, checked on screen.
@MainActor
struct UnsavedChangesTests {
    let state = AppState(presetLibrary: .noPresets)
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    private func editScale() {
        var fractal = state.scene.fractal
        fractal.scale = 2.5
        undoManager.asOneEvent { state.set(\.fractal, to: fractal, actionName: "Change Scale") }
    }

    @Test func startsSaved() {
        #expect(state.hasUnsavedChanges == false)
    }

    /// Compared, not counted: undoing back to the saved scene clears the dot.
    @Test func editThenUndoIsSavedAgain() {
        editScale()
        #expect(state.hasUnsavedChanges)
        undoManager.undo()
        #expect(state.hasUnsavedChanges == false)
    }

    /// The camera is saved in the file, so moving it counts (owner agreed 2026-11-29).
    @Test func cameraMoveCounts() {
        state.scene.camera.dolly(by: 0.5)
        #expect(state.hasUnsavedChanges)
    }

    @Test func mixerCounts() {
        var mixer = state.mixer
        mixer.b = Mixer.Channel(name: "B", from: SceneModelTests.edited)
        state.setMixer(mixer, actionName: "Put Preset in B")
        #expect(state.hasUnsavedChanges)
    }

    @Test func savingMarksSaved() {
        editScale()
        state.markSaved()
        #expect(state.hasUnsavedChanges == false)
    }

    /// An opened file (the user was asked first) is the new saved state, even over edits.
    @Test func openedFileIsSaved() {
        editScale()
        state.load(SceneModelTests.edited, from: URL(filePath: "/nowhere/B.foldscape"),
                   actionName: "Open Scene", countsAsSaved: true)
        #expect(state.hasUnsavedChanges == false)
    }

    /// A preset over a saved scene is a fresh start; over unsaved edits it keeps them counted,
    /// so quitting still asks (undo can bring them back).
    @Test func presetCountsAsSavedOnlyOverSavedScene() {
        state.load(SceneModelTests.edited, from: nil, actionName: "Choose Preset")
        #expect(state.hasUnsavedChanges == false)
        editScale()
        state.load(SceneModel(), from: nil, actionName: "Choose Preset")
        #expect(state.hasUnsavedChanges)
    }
}
