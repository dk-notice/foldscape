import Foundation
import Testing
@testable import Foldscape

/// A scene file with a damaged timeline or mixer: only what can't be read is left out, and what
/// was left out is reported, so the window can say so and Save can ask where instead of writing
/// over the file without it.
@Suite(.tags(.model))
struct DamagedFileTests {
    /// Three Camera keys, saved; then the middle key's camera is replaced with text, as a bad hand
    /// edit or a damaged disk might leave it.
    static func fileWithOneDamagedKey() throws -> Data {
        var timeline = Timeline()
        for time in [1.0, 2, 3] {
            var scene = SceneModel()
            scene.camera.dolly(by: time / 10)
            timeline.addKey(scene, at: time, in: [.camera])
        }
        var json = try #require(JSONSerialization.jsonObject(with: SceneFile.data(for: SceneModel(), timeline: timeline)) as? [String: Any])
        var file = try #require(json["timeline"] as? [String: Any])
        var tracks = try #require(file["tracks"] as? [String: Any])
        var keys = try #require(tracks["camera"] as? [[String: Any]])
        #expect(keys.count == 3)
        keys[1]["settings"] = ["camera": "broken"]
        tracks["camera"] = keys
        file["tracks"] = tracks
        json["timeline"] = file
        return try JSONSerialization.data(withJSONObject: json)
    }

    @Test func aDamagedKeyLeavesTheOthers() throws {
        let contents = try SceneFile.contents(from: Self.fileWithOneDamagedKey())
        #expect(contents.timeline.track(.camera).keys.map(\.time) == [1, 3])
        #expect(contents.leftOut == SceneFile.LeftOut(timelineKeys: 1))
    }

    @Test func anUndamagedFileLeavesNothingOut() throws {
        var timeline = Timeline()
        timeline.addKey(SceneModel(), at: 1)
        let data = try SceneFile.data(for: SceneModel(), mixer: Mixer(b: .init(name: "B", from: SceneModelTests.edited)), timeline: timeline)
        #expect(try SceneFile.contents(from: data).leftOut.isEmpty)
    }

    /// Files from before step 37a keep whole-scene keys: a damaged one is skipped the same way.
    /// (The last key differs, or the conversion would merge it with the first.)
    @Test func aDamagedOldKeyLeavesTheOthers() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": {}, "timeline": { "keys": ["#
            + #"{ "time": 1 }, { "time": "two" }, { "time": 3, "scene": { "fractal": { "scale": 2.5 } } } ] } }"#
        let contents = try SceneFile.contents(from: Data(json.utf8))
        #expect(contents.timeline.moments.map(\.time) == [1, 3])
        #expect(contents.leftOut == SceneFile.LeftOut(timelineKeys: 1))
    }

    /// Two keys past the longest length both come back to it, and the second has no room there. It
    /// is dropped, and reported like a damaged one, or Save would lose it without a word.
    @Test func aKeyWithNoRoomAtTheEndIsReported() throws {
        let json = #"{ "format": "foldscape-scene", "version": 2, "scene": {}, "timeline": { "tracks": { "camera": ["#
            + #"{ "time": 1 }, { "time": "two" }, { "time": 3700 }, { "time": 3800 } ] } } }"#
        let contents = try SceneFile.contents(from: Data(json.utf8))
        #expect(contents.timeline.track(.camera).keys.map(\.time) == [1, Timeline.lengthRange.upperBound])
        // The one that wouldn't read and the one without room.
        #expect(contents.leftOut == SceneFile.LeftOut(timelineKeys: 2))
    }

    @Test func aTimelineThatWontReadIsReported() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "scale": 2.5 } }, "timeline": { "tracks": 3 } }"#
        let contents = try SceneFile.contents(from: Data(json.utf8))
        #expect(contents.scene.fractal.scale == 2.5 && contents.timeline == Timeline())
        #expect(contents.leftOut == SceneFile.LeftOut(timeline: true))
    }

    @Test func aMixerThatWontReadIsReported() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "scale": 2.5 } },"#
            + #" "mixer": { "amount": 0.5, "b": { "fractal": { "scale": "big" } } } }"#
        let contents = try SceneFile.contents(from: Data(json.utf8))
        #expect(contents.scene.fractal.scale == 2.5 && contents.mixer == Mixer())
        #expect(contents.leftOut == SceneFile.LeftOut(mixer: true))
    }

    @Test func theAlertSaysWhatWasLeftOut() {
        #expect(SceneFile.LeftOut(timelineKeys: 1).sentence == "1 timeline key was damaged and left out.")
        #expect(SceneFile.LeftOut(timelineKeys: 2, mixer: true).sentence
            == "2 timeline keys and the mixer were damaged and left out.")
        #expect(SceneFile.LeftOut(timeline: true).sentence == "The timeline was damaged and left out.")
        #expect(SceneFile.LeftOut(mixer: true).sentence == "The mixer was damaged and left out.")
    }

    /// The window opens what could be read, but not as that file: Save asks where, so the
    /// original (with the damaged part a hand can still repair) isn't written over.
    @MainActor
    @Test func aDamagedFileOpensUntitled() throws {
        let state = AppState.forTests()
        let url = URL(filePath: "/nowhere/Spiral.foldscape")
        let damaged = try SceneFile.contents(from: Self.fileWithOneDamagedKey())
        state.load(damaged, from: url)
        #expect(state.fileURL == nil)
        #expect(state.timeline.keyCount == 2)
        #expect(state.hasUnsavedChanges == false)

        var whole = damaged
        whole.leftOut = SceneFile.LeftOut()
        state.load(whole, from: url)
        #expect(state.fileURL == url)
    }
}
