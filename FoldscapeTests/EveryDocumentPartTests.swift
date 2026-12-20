import Foundation
import Testing
@testable import Foldscape

/// A part added to `SceneDocument` (beside the live scene, mixer and timeline) must be stored by
/// `AppState`, undone, and saved and opened again. Every part has a default and `AppState`
/// builds the document part by part, as `SceneFile.Contents` holds it, so a new part would
/// compile and be lost without a word. `EverySettingTests` does the same for each setting inside
/// the scene.
@Suite(.tags(.model))
@MainActor
struct EveryDocumentPartTests {
    /// Every part changed from its default. The Sky key holds the live scene's sky, so the file's
    /// scene (the picture at the cursor, 0) opens as exactly this live scene.
    static let changed: SceneDocument = {
        var timeline = Timeline(length: 20, cameraPath: .straight)
        timeline.addKey(EverySettingTests.changed, at: 0, in: [.sky])
        timeline.addKey(SceneModel(), at: 5, in: [.sky])
        var slots = CameraSlots()
        slots[0] = OrbitCamera(target: [0.3, -0.2, 0.1], distance: 3.2, yaw: 45, pitch: -12, fieldOfView: 50)
        return SceneDocument(liveScene: EverySettingTests.changed, mixer: EverySettingTests.changedMixer,
                             timeline: timeline, cameraSlots: slots)
    }()

    /// So a part added later can't pass the other tests by staying at its default.
    @Test func everyPartIsChanged() {
        let standard = Mirror(reflecting: SceneDocument()).children
        let changed = Mirror(reflecting: Self.changed).children
        #expect(standard.count == changed.count)
        for (a, b) in zip(standard, changed) {
            #expect(String(describing: a.value) != String(describing: b.value),
                    "Give \(a.label ?? "?") a value other than its default in EveryDocumentPartTests.changed")
        }
    }

    @Test func theWindowKeepsEveryPart() {
        let state = AppState.forTests()
        state.document = Self.changed
        #expect(state.document == Self.changed)
    }

    /// Through the bytes Save writes and the path Open takes, then undone and redone.
    @Test func saveOpenAndUndoKeepEveryPart() throws {
        let saving = AppState.forTests()
        saving.document = Self.changed
        let contents = try SceneFile.contents(from: SceneFile.data(for: saving.fileContents))
        #expect(contents.leftOut.isEmpty)

        let opening = AppState.forTests()
        let undoManager = UndoManager.groupedByHand()
        opening.undoManager = undoManager
        let before = opening.document
        undoManager.asOneEvent { opening.load(contents, from: URL(filePath: "/nowhere/Every.foldscape")) }
        #expect(opening.document == Self.changed)

        // Undo never moves the live camera (`SceneDocument.withoutLiveCamera`).
        undoManager.undo()
        #expect(opening.document.withoutLiveCamera == before.withoutLiveCamera)
        undoManager.redo()
        #expect(opening.document.withoutLiveCamera == Self.changed.withoutLiveCamera)
    }
}
