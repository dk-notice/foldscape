import Foundation
import Testing
@testable import Foldscape

/// The scene document's rules (steps 35, 37b): where an edit at a time goes, which tracks it keys, what deleting the last key
/// leaves, and how undo leaves cameras alone. `TimelineUndoTests` checks the same through
/// `AppState` and its undo manager.
@Suite(.tags(.model))
nonisolated struct SceneDocumentTests {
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
        let document = SceneDocument().editing(edited, at: 5, autoKey: true)
        #expect(document.liveScene == edited)
        #expect(document.timeline.isEmpty)
        #expect(document.scene(at: 5) == edited)
    }

    @Test func onAKeyAnEditChangesThatKeyOnly() {
        let before = Self.twoKeys()
        let edited = Self.scaled(Self.b, 2.4)
        let document = before.editing(edited, at: 3, autoKey: true)
        #expect(document.timeline.moments.count == 2)
        #expect(document.scene(at: 3) == edited)
        #expect(document.scene(at: 1) == before.scene(at: 1) && document.timeline.moments[0] == before.timeline.moments[0])
        #expect(document.liveScene == before.liveScene)
    }

    @Test func betweenKeysAnEditAddsAKeyThere() {
        let before = Self.twoKeys()
        #expect(before.isBetweenKeys(at: 2) && !before.isBetweenKeys(at: 1))
        // The edit starts from the blend there.
        #expect(before.scene(at: 2) == SceneModel.blend(Self.a, Self.b, 0.5))
        let edited = Self.scaled(before.scene(at: 2), 2.2)
        let document = before.editing(edited, at: 2, autoKey: true)
        #expect(document.timeline.moments.map(\.time) == [1, 2, 3])
        #expect(document.scene(at: 2) == edited)
        #expect(document.keyIndex(at: 2) == 1)
    }

    /// A cursor within half a gap of a key is on it (the heading shows a filled ◆): an edit
    /// there starts from that key, so it changes only what was edited. It used to start from the
    /// blend at the exact cursor and write that blend's other values into the key.
    @Test func anEditAHairOffAKeyChangesOnlyWhatWasEdited() {
        var before = SceneDocument()
        before.timeline.addKey(Self.a, at: 0, easing: .hold)
        before.addKey(Self.b, at: 1)
        #expect(before.keyIndex(at: 0.995) == 1)
        #expect(before.scene(at: 0.995) == before.scene(at: 1))
        var edited = before.scene(at: 0.995)
        edited.material.roughness = 0.25
        let document = before.editing(edited, at: 0.995, autoKey: true)
        var expected = Self.b.material
        expected.roughness = 0.25
        #expect(document.scene(at: 1).material == expected)
        #expect(document.timeline.moments.map(\.time) == [0, 1])
        #expect(document.scene(at: 0) == before.scene(at: 0))
    }

    /// An edit a little more than half a gap from a key lands a whole gap from it, nearer the
    /// cursor than the old key: the cursor is then on the new key and shows it.
    @Test func anEditJustOffAKeyIsShownAtTheCursor() {
        let before = Self.twoKeys()
        let edited = Self.scaled(before.scene(at: 1.015), 2.2)
        let document = before.editing(edited, at: 1.015, autoKey: true)
        #expect(document.timeline.moments.map(\.time) == [1, 1 + Timeline.minimumGap, 3])
        #expect(document.keyIndex(at: 1.015) == 1)
        #expect(document.scene(at: 1.015).fractal == edited.fractal)
    }

    /// A mark can hold keys of different tracks a few milliseconds apart (a lane's key dragged
    /// against its own neighbour stops short of the mark it was joining). On that mark each track
    /// shows and edits its own key: here the Camera key 0.005 s on, not the camera held from 0 s.
    @Test func onAMarkEachTrackShowsAndEditsItsOwnKey() throws {
        func seen(from distance: Double) -> SceneModel {
            var scene = SceneModel()
            scene.camera = Self.camera(distance: distance)
            return scene
        }
        var timeline = Timeline()
        timeline.addKey(seen(from: 3), at: 0, in: [.camera], easing: .hold)
        timeline.addKey(seen(from: 9), at: 2.5, in: [.camera])
        timeline.addKey(Self.a, at: 2, in: [.shape])
        // Moved by hand to 2.005 s: one mark at 2 s.
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(timeline)) as? [String: Any])
        var tracks = try #require(json["tracks"] as? [String: Any])
        var camera = try #require(tracks["camera"] as? [[String: Any]])
        camera[1]["time"] = 2.005
        tracks["camera"] = camera
        json["tracks"] = tracks
        var before = SceneDocument()
        before.timeline = try JSONDecoder().decode(Timeline.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(before.timeline.moments.map(\.time) == [0, 2])
        #expect(before.scene(at: 2).camera.distance == 9)
        var edited = before.scene(at: 2)
        edited.camera.fieldOfView = 30
        let document = before.editing(edited, at: 2, autoKey: true)
        let key = try #require(document.timeline.track(.camera).keys.last)
        #expect(key.time == 2.005 && key.scene.camera.distance == 9 && key.scene.camera.fieldOfView == 30)
    }

    /// Only the paused picture snaps to a key: playback and videos show the exact blend.
    @Test func playbackShowsTheExactBlendBesideAKey() {
        let document = Self.twoKeys()
        #expect(document.playingScene(at: 1.005) != document.scene(at: 1))
        #expect(document.playingScene(at: 1.005) == document.timeline.scene(at: 1.005, over: document.liveScene))
    }

    // MARK: Which tracks an edit keys (step 37b)

    static func keyTimes(_ document: SceneDocument, _ name: Track.Name) -> [Double] {
        document.timeline.track(name).keys.map(\.time)
    }

    @Test func betweenKeysAnEditKeysOnlyTheTracksItChanges() {
        let document = Self.twoKeys().editing(Self.scaled(Self.twoKeys().scene(at: 2), 2.2), at: 2, autoKey: true)
        #expect(Self.keyTimes(document, .shape) == [1, 2, 3])
        for name in Track.Name.allCases where name != .shape {
            #expect(Self.keyTimes(document, name) == [1, 3], "\(name)")
        }
    }

    /// Orbiting between keys adds a Camera key and nothing else.
    @Test func orbitingBetweenKeysAddsOnlyACameraKey() {
        let before = Self.twoKeys()
        var turned = before.scene(at: 2)
        turned.camera = Self.camera(distance: 9)
        let document = before.editing(turned, at: 2, autoKey: true)
        #expect(Self.keyTimes(document, .camera) == [1, 2, 3])
        #expect(Self.keyTimes(document, .shape) == [1, 3] && Self.keyTimes(document, .post) == [1, 3])
        #expect(before.addsKey(document))
        #expect(document.scene(at: 2) == turned)
    }

    /// A track with no keys keeps using the live scene, even while other tracks have keys.
    @Test func anEditInAnEmptyTrackChangesTheLiveScene() {
        var before = SceneDocument()
        before.timeline.addKey(Self.a, at: 1, in: [.camera])
        before.timeline.addKey(Self.b, at: 3, in: [.camera])
        var edited = before.scene(at: 2)
        edited.material = Self.b.material
        let document = before.editing(edited, at: 2, autoKey: true)
        #expect(document.timeline.track(.surface).keys.isEmpty)
        #expect(document.liveScene.material == Self.b.material)
        #expect(document.timeline == before.timeline && !before.addsKey(document))
        #expect(document.scene(at: 0).material == Self.b.material)
    }

    /// The step's aim: the camera moves on one schedule while the colors change on another,
    /// each built by editing at the cursor.
    @Test func cameraAndColorsKeepTheirOwnSchedules() {
        var document = SceneDocument()
        document.addKey(Self.a, at: 0)
        func edit(at time: Double, _ change: (inout SceneModel) -> Void) {
            var scene = document.scene(at: time)
            change(&scene)
            document = document.editing(scene, at: time, autoKey: true)
        }
        edit(at: 4) { $0.camera = Self.camera(distance: 12) }
        edit(at: 2) { $0.material = Self.b.material }
        edit(at: 6) { $0.material = Self.a.material }
        #expect(Self.keyTimes(document, .camera) == [0, 4])
        #expect(Self.keyTimes(document, .surface) == [0, 2, 6])
        #expect(Self.keyTimes(document, .shape) == [0])
        #expect(document.timeline.moments.map(\.time) == [0, 2, 4, 6])
        // At 3 s the camera is three quarters of the way out, the colors a quarter of the way back.
        let atThree = document.scene(at: 3)
        #expect(atThree.camera == OrbitCamera.blend(Self.a.camera, Self.camera(distance: 12), 0.75))
        #expect(atThree.material == Material.blend(Self.b.material, Self.a.material, 0.25))
        // The camera's key at 4 s didn't pin the colors there.
        #expect(document.scene(at: 4).material == Material.blend(Self.b.material, Self.a.material, 0.5))
    }

    @Test func aNewKeyTakesTheEasingBeforeIt() {
        var before = SceneDocument()
        before.timeline.addKey(Self.a, at: 1, easing: .ease)
        before.timeline.addKey(Self.b, at: 3, in: [.camera], easing: .hold)
        func easing(_ document: SceneDocument, _ name: Track.Name, at time: Double) -> Timeline.Easing? {
            document.timeline.track(name).keys.first { $0.time == time }?.easing
        }
        // Between keys: the track's key before it.
        let between = before.editing(Self.scaled(before.scene(at: 2), 2.2), at: 2, autoKey: true)
        #expect(easing(between, .shape, at: 2) == .ease)
        // Before the first key: the default.
        let first = before.editing(Self.scaled(before.scene(at: 0.5), 2.2), at: 0.5, autoKey: true)
        #expect(easing(first, .shape, at: 0.5) == .steady)
        // On a moment another track already keys: that moment's easing, so its mark stays.
        let onMoment = before.editing(Self.scaled(before.scene(at: 3), 2.2), at: 3, autoKey: true)
        #expect(easing(onMoment, .shape, at: 3) == .hold)
    }

    /// Add Key fills the tracks a moment lacks; on a moment every track keys, it has nothing to do.
    @Test func addKeyFillsAMomentOnlySomeTracksKey() {
        var document = SceneDocument()
        document.timeline.addKey(Self.a, at: 1, in: [.camera])
        #expect(document.canAddKey(at: 2) && document.canAddKey(at: 1))
        let scene = document.scene(at: 1)
        document.addKey(scene, at: 1)
        #expect(Track.Name.allCases.allSatisfy { Self.keyTimes(document, $0) == [1] })
        #expect(document.scene(at: 1) == scene)
        #expect(document.canAddKey(at: 1) == false)
    }

    @Test func clearingATrackKeepsItsValueAtTheCursor() {
        let before = Self.twoKeys()
        var document = before
        document.clearTracks([.surface], at: 2)
        #expect(document.timeline.track(.surface).keys.isEmpty)
        #expect(Self.keyTimes(document, .shape) == [1, 3])
        #expect(document.scene(at: 2) == before.scene(at: 2))
        #expect(document.scene(at: 3).material == before.scene(at: 2).material)
    }

    @Test func withoutKeysNothingIsBetweenKeys() {
        #expect(SceneDocument().isBetweenKeys(at: 0) == false)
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
        #expect(document.timeline.moments.map(\.time) == [1])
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
        var scene = moved.scene(at: 1)
        scene.camera = Self.camera(distance: 9)
        moved = moved.editing(scene, at: 1, autoKey: true)
        #expect(moved.withoutLiveCamera != Self.twoKeys().withoutLiveCamera)
    }

    @Test func aStateThatComesBackKeepsTodaysCameras() {
        let undone = Self.twoKeys()
        var current = undone
        current.liveScene.camera = Self.camera(distance: 8)
        var key = current.scene(at: 1)
        key.camera = Self.camera(distance: 6)
        current = current.editing(key, at: 1, autoKey: true)
        current.deleteKey(at: 1)  // the 3 s key goes; undo brings it back

        let restored = undone.keepingCameras(of: current)
        #expect(restored.liveScene.camera == current.liveScene.camera)
        #expect(restored.scene(at: 1).camera == current.scene(at: 1).camera)
        // The key that comes back brings its own camera.
        #expect(restored.scene(at: 3).camera == undone.scene(at: 3).camera)
        // Everything but cameras is the undone state's.
        #expect(restored.withoutLiveCamera.timeline.moments.map(\.time) == [1, 3])
        #expect(restored.scene(at: 1).fractal == undone.scene(at: 1).fractal)
    }
}
