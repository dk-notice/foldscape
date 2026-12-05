import Foundation
import Testing
@testable import Foldscape

/// The scene document's rules (step 35): where an edit at a time goes, what deleting the last key
/// leaves, and how undo leaves cameras alone. `TimelineUndoTests` checks the same through
/// `AppState` and its undo manager.
struct SceneDocumentTests {
    static let a = SceneModel()
    static let b = SceneModelTests.edited

    /// Keys at 1 s (`a`) and 3 s (`b`).
    static func twoKeys() -> SceneDocument {
        var document = SceneDocument()
        document.addKey(a, at: 1)
        document.addKey(b, at: 3)
        return document
    }

    static func scaled(_ scene: SceneModel, _ scale: Double) -> SceneModel {
        var scene = scene
        scene.fractal.scale = scale
        return scene
    }

    static func camera(distance: Double) -> OrbitCamera {
        var camera = OrbitCamera()
        camera.distance = distance
        return camera
    }

    // MARK: Where an edit goes

    @Test func withoutKeysAnEditIsTheLiveScene() {
        let edited = Self.scaled(Self.a, 3)
        let document = SceneDocument().editing(edited, at: 5)
        #expect(document.liveScene == edited)
        #expect(document.timeline.isEmpty)
        #expect(document.scene(at: 5) == edited)
    }

    @Test func onAKeyAnEditChangesThatKeyOnly() {
        let before = Self.twoKeys()
        let edited = Self.scaled(Self.b, 2.4)
        let document = before.editing(edited, at: 3)
        #expect(document.timeline.keys.count == 2)
        #expect(document.timeline.keys[1].scene == edited)
        #expect(document.timeline.keys[0] == before.timeline.keys[0])
        #expect(document.liveScene == before.liveScene)
    }

    @Test func betweenKeysAnEditAddsAKeyThere() {
        let before = Self.twoKeys()
        #expect(before.isBetweenKeys(at: 2) && !before.isBetweenKeys(at: 1))
        // The edit starts from the blend there.
        #expect(before.scene(at: 2) == SceneModel.blend(Self.a, Self.b, 0.5))
        let edited = Self.scaled(before.scene(at: 2), 2.2)
        let document = before.editing(edited, at: 2)
        #expect(document.timeline.keys.map(\.time) == [1, 2, 3])
        #expect(document.timeline.keys[1].scene == edited)
        #expect(document.keyIndex(at: 2) == 1)
    }

    @Test func withoutKeysNothingIsBetweenKeys() {
        #expect(!SceneDocument().isBetweenKeys(at: 0))
        #expect(SceneDocument().keyIndex(at: 0) == nil)
    }

    // MARK: Deleting keys

    @Test func deletingTheLastKeyKeepsItsScene() {
        var document = SceneDocument()
        var scene = Self.b
        scene.camera = Self.camera(distance: 7)
        document.addKey(scene, at: 2)
        document.deleteKey(at: 0)
        #expect(document.timeline.isEmpty)
        #expect(document.liveScene == scene)  // camera included
    }

    @Test func deletingAKeyWithOthersLeftLeavesTheLiveScene() {
        var document = Self.twoKeys()
        let live = document.liveScene
        document.deleteKey(at: 1)
        #expect(document.timeline.keys.map(\.time) == [1])
        #expect(document.liveScene == live)
    }

    // MARK: Undo and cameras

    @Test func undoIgnoresTheLiveCamera() {
        var turned = SceneDocument()
        turned.liveScene.camera = Self.camera(distance: 9)
        #expect(turned != SceneDocument())
        #expect(turned.withoutLiveCamera == SceneDocument().withoutLiveCamera)
    }

    @Test func undoStillSeesAKeysCamera() {
        var moved = Self.twoKeys()
        var scene = moved.timeline.keys[0].scene
        scene.camera = Self.camera(distance: 9)
        moved = moved.editing(scene, at: 1)
        #expect(moved.withoutLiveCamera != Self.twoKeys().withoutLiveCamera)
    }

    @Test func aStateThatComesBackKeepsTodaysCameras() {
        let undone = Self.twoKeys()
        var current = undone
        current.liveScene.camera = Self.camera(distance: 8)
        var key = current.timeline.keys[0].scene
        key.camera = Self.camera(distance: 6)
        current = current.editing(key, at: 1)
        current.deleteKey(at: 1)  // the 3 s key goes; undo brings it back

        let restored = undone.keepingCameras(of: current)
        #expect(restored.liveScene.camera == current.liveScene.camera)
        #expect(restored.timeline.keys[0].scene.camera == current.timeline.keys[0].scene.camera)
        // The key that comes back brings its own camera.
        #expect(restored.timeline.keys[1].scene.camera == undone.timeline.keys[1].scene.camera)
        // Everything but cameras is the undone state's.
        #expect(restored.withoutLiveCamera.timeline.keys.map(\.time) == [1, 3])
        #expect(restored.timeline.keys[0].scene.fractal == undone.timeline.keys[0].scene.fractal)
    }
}
