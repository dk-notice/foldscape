import Foundation
import Testing
@testable import Foldscape

/// Step 65f: the control channel edits keys at an exact time, each named by track and time,
/// through `respondToControl`, the route a script's command takes.
@Suite(.tags(.model))
@MainActor
struct ControlKeyEditTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    /// Shape keys at 0 s (scale 2) and 4 s (scale 3), and a Camera turntable at 0 s and 10 s,
    /// on the straight camera path, with the cursor left at 1 s.
    init() {
        state.undoManager = undoManager
        setScale(2)
        undoManager.asOneEvent { state.addKey(in: .track(.shape)) }
        state.currentTime = 4
        setScale(3)
        undoManager.asOneEvent { state.applyQuickLoop(.turntable360) }
        undoManager.asOneEvent { state.setCameraPath(.straight) }
        state.currentTime = 1
    }

    private func setScale(_ scale: Double) {
        var fractal = state.scene.fractal
        fractal.scale = scale
        undoManager.asOneEvent { state.set(\.fractal, to: fractal, actionName: "Change Scale") }
    }

    private func shape(_ index: Int) -> Track.Key { state.timeline.track(.shape).keys[index] }
    private func camera(_ index: Int) -> Track.Key { state.timeline.track(.camera).keys[index] }

    /// An edit that goes through: its reply, read as JSON.
    private func edit(_ command: String, sourceLocation: SourceLocation = #_sourceLocation) async throws -> [String: Any] {
        let reply = await state.respondToControl(command)
        let object = try JSONSerialization.jsonObject(with: Data(reply.utf8)) as? [String: Any]
        return try #require(object, "\(command) replied \(reply)", sourceLocation: sourceLocation)
    }

    /// An edit that is refused: its error, having checked that nothing changed, the cursor and
    /// what undo would do included.
    private func refusal(_ command: String, sourceLocation: SourceLocation = #_sourceLocation) async -> String {
        let before = state.document, time = state.currentTime, undoName = undoManager.undoActionName
        let reply = await state.respondToControl(command)
        #expect(reply.hasPrefix("error: "), "\(command) replied \(reply)", sourceLocation: sourceLocation)
        #expect(state.document == before, "\(command) changed the document", sourceLocation: sourceLocation)
        #expect(state.currentTime == time, sourceLocation: sourceLocation)
        #expect(undoManager.undoActionName == undoName, sourceLocation: sourceLocation)
        return String(reply.dropFirst("error: ".count))
    }

    private func keys(_ reply: [String: Any]) -> [[String: Any]] { reply["keys"] as? [[String: Any]] ?? [] }
    private func notes(_ reply: [String: Any]) -> [String] { reply["notes"] as? [String] ?? [] }

    @Test func aPartialEditChangesOnlyTheValuesItNames() async throws {
        let before = state.document
        var expected = shape(1).scene
        expected.fractal.scale = 2.5

        let reply = try await edit(#"key set shape@4 {"fractal": {"scale": 2.5}}"#)
        #expect(shape(1).scene == expected)
        #expect(shape(1).id == before.timeline.track(.shape).keys[1].id)
        #expect(shape(0) == before.timeline.track(.shape).keys[0])
        #expect(state.timeline.track(.camera) == before.timeline.track(.camera))
        #expect(state.liveScene == before.liveScene)
        #expect(state.currentTime == 1)
        #expect(reply["undo"] as? String == "Edit Key")
        #expect((keys(reply).first?["values"] as? [String: Any])?["fractal.scale"] as? Double == 2.5)
        undoManager.undo()
        #expect(state.document == before)
        undoManager.redo()

        // A value out of range is stored clamped, and the reply gives what was stored.
        let clamped = try await edit(#"key set shape@4 {"fractal":{"scale":99}}"#)
        let stored = try #require((keys(clamped).first?["values"] as? [String: Any])?["fractal.scale"] as? Double)
        #expect(stored == shape(1).scene.fractal.scale && stored < 99)

        // The same value again changes nothing and makes no undo step.
        let again = try await edit(#"key set shape@4 {"fractal":{"scale":99}}"#)
        #expect(again["changed"] as? Bool == false)
        #expect(again["undo"] is NSNull)

        // One patch across a moment's tracks: each key takes its own part.
        let both = try await edit(#"key set all@0 {"fractal":{"scale":2.2},"camera":{"pitch":20}}"#)
        #expect(shape(0).scene.fractal.scale == 2.2)
        #expect(camera(0).scene.camera.pitch == 20)
        #expect(keys(both).count == 2)
        // Undo takes back the shape's part only, and the reply said so.
        #expect(both["undo"] as? String == "Edit Key")
        #expect(notes(both).contains { $0.hasPrefix("a camera's values are not undone: undo leaves the camera") })
        undoManager.undo()
        #expect(shape(0).scene.fractal.scale == 2 && camera(0).scene.camera.pitch == 20)
        undoManager.redo()

        // Refused whole: a misspelling, a value whose track has no key there (though another
        // part of the patch could have applied), a key that isn't there, and text that isn't JSON.
        #expect(await refusal(#"key set shape@4 {"fractal":{"scael":2}}"#) == "unknown key 'fractal.scael'")
        #expect(await refusal(#"key set shape@4 {"fractal":{"scale":2},"material":{"roughness":0.2}}"#)
                .hasPrefix("'material' is a surface value, and this edit is to shape"))
        #expect(await refusal(#"key set lane:light@0 {"lighting":{"fog":{}}}"#).hasPrefix("no lane:light key at 0 s"))
        #expect(await refusal(#"key set shape@2 {"fractal":{"scale":2}}"#).hasPrefix("no shape key at 2 s"))
        #expect(await refusal("key set shape@4 scale=2").hasPrefix("patch must be a JSON object"))
        #expect(await refusal(#"key set all@0 {"lighting":5}"#).hasPrefix("patch doesn't fit the scene"))
    }

    @Test func aCameraKeysValuesAreSetButNotUndoneLikeEveryCamera() async throws {
        let undoName = undoManager.undoActionName
        let reply = try await edit(#"key set camera@10 {"camera":{"pitch":35,"distance":4}}"#)
        #expect(camera(1).scene.camera.pitch == 35)
        #expect(camera(1).scene.camera.distance == 4)
        #expect(camera(0).scene.camera.pitch != 35)
        #expect(reply["changed"] as? Bool == true)
        #expect(reply["undo"] is NSNull)
        #expect(notes(reply) == ["a camera's values are not undone: this made no undo step"])
        #expect(undoManager.undoActionName == undoName)
    }

    @Test func addPutsAKeyAtAnExactTimeHoldingWhatTheClipShowsThere() async throws {
        let before = state.document
        let reply = try await edit("key add shape@2")
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 2, 4])
        // Halfway between scale 2 and 3, so the clip plays as before on both sides of it.
        #expect(shape(1).scene.fractal.scale == 2.5)
        #expect(abs(state.document.playingScene(at: 1).fractal.scale - before.playingScene(at: 1).fractal.scale) < 1e-12)
        #expect(state.timeline.track(.camera) == before.timeline.track(.camera))
        #expect(state.currentTime == 1)
        #expect(keys(reply).first?["time"] as? Double == 2)
        #expect(notes(reply).isEmpty)
        undoManager.undo()
        #expect(state.document == before)

        // With a partial edit on top, in a track that had no keys: the rest is the live scene's.
        let surface = try await edit(#"key add surface@1.5 {"material":{"roughness":0.3}}"#)
        var expected = Track.Name.surface.isolated(before.liveScene)
        expected.material.roughness = 0.3
        #expect(state.timeline.track(.surface).keys.map(\.scene) == [expected])
        #expect((keys(surface).first?["values"] as? [String: Any])?["material.roughness"] as? Double == 0.3)

        // A row adds only where its tracks have no key yet; where they all do, it says so.
        let placement = try await edit("key add lane:shape@4")
        #expect(keys(placement).map { $0["track"] as? String } == ["placement"])
        #expect(await refusal("key add lane:shape@4") == "lane:shape already has a key at 4 s: change it with 'key set'")
        #expect(await refusal(#"key add sky@3 {"fractal":{"scale":2}}"#).hasPrefix("'fractal' is a shape value, and this edit is to sky"))
        #expect(await refusal("key add shape@11") == "11 s is past the clip's end (length 10 s)")

        // Too close to a key it is kept a gap away, or joins the moment; either way it is said.
        let nudged = try await edit("key add lens@4.015")
        #expect(keys(nudged).first?["time"] as? Double == 4.02)
        #expect(notes(nudged).first?.hasPrefix("asked 4.015 s: stored at 4.02 s") == true)
        let joined = try await edit("key add post@4.004")
        #expect(keys(joined).first?["time"] as? Double == 4)
        #expect(notes(joined).first?.hasPrefix("asked 4.004 s: joined the keys already at 4 s") == true)
    }

    @Test func aKeyAddedInsideASpinSharesItsTurnsAndSaysSo() async throws {
        let before = state.document
        let reply = try await edit("key add camera@2.5")
        // A quarter of the way round one full turn: the camera plays as it did.
        for time in [1.0, 2.5, 6.0] {
            let was = before.playingScene(at: time).camera.yaw, now = state.document.playingScene(at: time).camera.yaw
            #expect(abs(remainder(was - now, 360)) < 1e-9, "yaw at \(time) s")
        }
        // The one turn is still there, now on the new key's stretch, and the reply names both
        // the key that gave it up and the key that took it.
        #expect(state.timeline.track(.camera).keys.map(\.turns) == [0, 1, 0])
        #expect(notes(reply) == ["the camera key at 0 s now has 0 turns (it had 1)",
                                 "the camera key at 2.5 s is new inside a spin and takes 1 of its turns"])
    }

    @Test func moveKeepsAKeysPlaceAmongItsTracksKeys() async throws {
        let id = shape(1).id
        let reply = try await edit("key move shape@4 6")
        #expect(shape(1).time == 6 && shape(1).id == id)
        #expect(reply["undo"] as? String == "Move Key")
        #expect(state.currentTime == 1)

        #expect(await refusal("key move shape@0 7").hasPrefix("can't move shape@0 to 7 s: it would pass its track's key at 6 s"))
        #expect(await refusal("key move shape@6 0.005") == "can't move shape@6 to 0.005 s: its track already has a key at 0 s")
        #expect(await refusal("key move shape@6 12") == "12 s is past the clip's end (length 10 s)")

        // Another track's key is no obstacle: within a gap of one, the key joins its moment.
        let joined = try await edit("key move id:\(id.uuidString.prefix(8)) 9.99")
        #expect(shape(1).time == 10)
        #expect(notes(joined).first?.hasPrefix("asked 9.99 s: joined the keys already at 10 s") == true)
        // A whole moment moves as one, and stops a gap short of its own track's neighbour.
        let nudged = try await edit("key move all@0 9.985")
        #expect(shape(0).time == 9.98 && camera(0).time == 9.98)
        #expect(notes(nudged).first?.hasPrefix("asked 9.985 s: stored at 9.98 s") == true)
    }

    @Test func copyPutsAKeysSettingsAtAnotherTimeEvenPastOtherKeys() async throws {
        let before = state.document
        let reply = try await edit("key copy shape@0 10")
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 4, 10])
        #expect(shape(2).scene == shape(0).scene && shape(2).id != shape(0).id)
        #expect(reply["undo"] as? String == "Copy Key")
        undoManager.undo()
        #expect(state.document == before)

        // Onto a key of the same track it replaces that key's settings, the camera's too, and
        // says which key it was.
        _ = try await edit(#"key set camera@0 {"camera":{"pitch":20}}"#)
        let last = camera(1)
        let replaced = try await edit("key copy camera@0 10")
        #expect(camera(1).id == last.id && camera(1).scene.camera.pitch == 20)
        #expect(replaced["undo"] is NSNull)
        #expect(notes(replaced).contains { $0.hasPrefix("replaced the settings of the camera key already at 10 s") })

        #expect(await refusal("key copy shape@4 4.004").hasSuffix("that is where the key is"))
        #expect(await refusal("key copy shape@4 10.5").hasSuffix("past the clip's end (length 10 s)"))
    }

    @Test func deleteAndClearRemoveOnlyTheKeysNamed() async throws {
        let before = state.document
        let reply = try await edit("key delete shape@4")
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0])
        #expect(state.timeline.track(.camera) == before.timeline.track(.camera))
        #expect((reply["removed"] as? [[String: Any]])?.first?["time"] as? Double == 4)
        #expect(reply["undo"] as? String == "Delete Key")
        undoManager.undo()
        #expect(state.document.withoutLiveCamera == before.withoutLiveCamera)

        // A track's last key gone, its settings there stay as the live scene's.
        _ = try await edit("key delete shape@4")
        let emptied = try await edit("key delete all@0")
        #expect(state.timeline.track(.shape).keys.isEmpty)
        #expect(state.liveScene.fractal.scale == 2)
        #expect(state.timeline.track(.camera).keys.map(\.time) == [10])
        #expect(notes(emptied).contains { $0.hasPrefix("shape has no keys left") })

        let cleared = try await edit("key clear lane:camera")
        #expect(state.timeline.isEmpty)
        #expect(cleared["undo"] as? String == "Clear Camera Lane")
        #expect(await refusal("key clear lane:camera") == "lane:camera has no keys to clear")
    }

    @Test func easingTurnsAndHandlesAreSetOnTheKeyNamed() async throws {
        _ = try await edit("key handle shape@0 out 0.4 0.1")
        _ = try await edit("key handle shape@4 in 0.25 0")
        #expect(shape(0).outHandle == CurveHandle(dx: 0.4, dy: 0.1))
        #expect(shape(1).inHandle == CurveHandle(dx: 0.25, dy: 0))
        #expect(await refusal("key handle shape@0 in 0.3 0.3").hasSuffix("is its track's first: nothing arrives at it"))
        #expect(await refusal("key handle shape@4 out 0.3 0.3").hasSuffix("is its track's last: nothing leaves it"))
        #expect(await refusal("key handle shape@0 out 1.5 0") == "a handle's dx and dy are each from 0 to 1")

        // Hold leaves nothing to shape on the way to the next key: the handles it clears are named.
        let held = try await edit("key ease shape@0 hold")
        #expect(shape(0).easing == .hold && camera(0).easing == .steady)
        #expect(shape(0).outHandle == nil && shape(1).inHandle == nil)
        #expect(notes(held).count == 2 && notes(held).allSatisfy { $0.contains("lost its custom") })
        #expect(held["undo"] as? String == "Change Easing")
        #expect(await refusal("key handle shape@4 in 0.3 0.3").contains("holds, then jumps"))

        _ = try await edit("key ease shape@0 ease")
        _ = try await edit("key handle shape@0 out 0.4 0.1")
        let reset = try await edit("key handle shape@0 reset")
        #expect(shape(0).outHandle == nil && reset["changed"] as? Bool == true)

        let turned = try await edit("key turns camera@0 -2")
        #expect(camera(0).turns == -2)
        #expect(keys(turned).first?["turns"] as? Int == -2)
        #expect(await refusal("key turns camera@10 1").hasPrefix("that is its track's last key"))
        #expect(await refusal("key turns shape@0 1") == "only Camera and Placement keys take turns")
        #expect(await refusal("key turns all@0 1").hasPrefix("'all' has no turns of its own"))
        #expect(await refusal("key turns camera@0 21") == "turns are whole numbers from -20 to 20")
    }

    @Test func aRefusedEditLeavesATweakNotKeyedAndPlaybackAlone() async throws {
        state.playback = Playback(startTime: 1, startInstant: .now)
        _ = await state.respondToControl("key move shape@4 12")
        #expect(state.isPlaying)
        // One that goes through stops on the frame shown, as every edit does.
        _ = try await edit("key ease shape@4 ease")
        #expect(state.isPlaying == false)

        state.autoKey = false
        state.currentTime = 2
        setScale(2.9)
        #expect(await refusal("key delete shape@4").hasPrefix("a tweak not keyed is waiting on shape"))
        #expect(state.hasUnkeyedPreview)
    }

    @Test func theKeyCommandsParseWithTheirJSONWhole() {
        #expect(ControlCommand.parse("key add") == .success(.addKey))
        #expect(ControlCommand.parse(#"key set all@3 {"fractal": {"scale": 2.5}}"#)
                == .success(.keyEdit(.set(.at(.allKeys, time: 3), patch: #"{"fractal": {"scale": 2.5}}"#))))
        #expect(ControlCommand.parse("key add lane:light@0.5") == .success(.keyEdit(.add(.lane(.light), time: 0.5, patch: nil))))
        #expect(ControlCommand.parse("key handle sky@1 reset") == .success(.keyEdit(.resetHandles(.at(.track(.sky), time: 1)))))
        // A new key has no id to be named by, and each edit takes exactly what it needs.
        for line in ["key add id:7f3a9c1e", "key set shape@3", "key move shape@3", "key move shape@3 4 5",
                     "key delete shape@3 now", "key ease shape@3 slow", "key turns camera@0 1.5", "key clear shape@3"] {
            guard case .failure = ControlCommand.parse(line) else {
                Issue.record("'\(line)' should not parse")
                continue
            }
        }
    }
}
