import Foundation
import Testing
@testable import Foldscape

/// What counts as an unsaved change (step 12c): the window's dot and "Save changes?" go by
/// `AppState.hasUnsavedChanges`. The questions themselves are alerts, checked on screen.
@Suite(.tags(.model))
@MainActor
struct UnsavedChangesTests {
    let state = AppState.forTests()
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

    /// During the mouse-wheel commit window, the moved camera already counts as unsaved, and
    /// saving commits it immediately so the delayed timer doesn't re-dirty the file.
    @Test func mouseWheelMoveCountsAsUnsavedAndSaveDoesNotReDirty() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "UnsavedWheel-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "Scene.foldscape")
        state.fileURL = file
        state.markSaved()

        state.moveCamera { $0.dolly(by: 0.5) }
        state.commitMovingCamera(afterStillFor: .milliseconds(50))
        let pending = state.stillWheelCommit
        #expect(state.hasUnsavedChanges)
        #expect(state.save())
        await pending?.value
        #expect(state.hasUnsavedChanges == false)
        let saved = try SceneFile.scene(from: Data(contentsOf: file))
        #expect(saved.camera.distance == OrbitCamera().distance * 0.5)
    }

    /// File → New Scene resets the scene, camera, mixer, timeline, file link, and transient
    /// viewing modes back to a clean default Untitled state while keeping session pins intact.
    @Test func newSceneResetsDocumentWorkspaceAndMarksClean() {
        state.fileURL = URL(filePath: "/tmp/Old.foldscape")
        state.markSaved()
        editScale()
        state.scene.camera.yaw = 90
        state.fillMixerB(named: "Other", from: SceneModelTests.edited, actionName: "Fill B")
        state.setMixer(Mixer(b: state.mixer.b, amount: 0.5), actionName: "Mix")
        state.addKey()
        state.currentTime = 2
        state.selectedRow = .lane(.shape)
        state.addLight()
        #expect(state.viewport.selectedLight != .sun)
        let keptPin = state.pinSnapshot()
        state.openVariations()
        #expect(state.workspace.showsVariations)
        state.viewport.moveTarget = .light
        state.viewport.debugView = .normals
        state.viewport.solosLight = true
        state.workspace.showsOnlyAnimated = true

        state.resetToNewScene()

        #expect(state.scene == SceneModel())
        #expect(state.mixer == Mixer())
        #expect(state.timeline == Timeline())
        #expect(state.currentTime == 0)
        #expect(state.fileURL == nil)
        #expect(state.displayName == "Untitled")
        #expect(state.hasUnsavedChanges == false)
        #expect(state.studio.snapshots == [keptPin])
        #expect(state.workspace.showsPinsStrip == false)
        #expect(state.workspace.showsVariations == false)
        #expect(state.viewport.moveTarget == .camera)
        #expect(state.viewport.debugView == .shaded)
        #expect(state.viewport.solosLight == false)
        #expect(state.workspace.showsOnlyAnimated == false)
        #expect(state.viewport.selectedLight == .sun)
        #expect(state.selectedRow == .allKeys)
        #expect(undoManager.undoActionName == "New Scene")
        // Pin numbering continues across New Scene rather than resetting to "Pin 1".
        #expect(state.pinSnapshot().name == "Pin 2")

        // Accidental New Scene can still be undone back to the prior document and file URL.
        undoManager.undo()
        #expect(state.scene.fractal.scale == 2.5)
        #expect(state.fileURL == URL(filePath: "/tmp/Old.foldscape"))
        #expect(state.timeline.isEmpty == false)
        #expect(state.hasUnsavedChanges)
    }
}
