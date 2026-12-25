import Foundation
import Testing
@testable import Foldscape

/// Step 65e: the control channel reads the timeline and directs it, through
/// `respondToControl`, the route a script's command takes.
@Suite(.tags(.model))
@MainActor
struct ControlTimelineTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    private func setScale(_ scale: Double) {
        var fractal = state.scene.fractal
        fractal.scale = scale
        undoManager.asOneEvent { state.set(\.fractal, to: fractal, actionName: "Change Scale") }
    }

    /// Shape keys at 0 s (scale 2) and 4 s (scale 3), and a Camera turntable at 0 s and 10 s.
    private func makeClip() {
        setScale(2)
        undoManager.asOneEvent { state.addKey(in: .track(.shape)) }
        state.currentTime = 4
        setScale(3)
        undoManager.asOneEvent { state.applyQuickLoop(.turntable360) }
    }

    private func json(_ command: String, sourceLocation: SourceLocation = #_sourceLocation) async throws -> [String: Any] {
        let reply = await state.respondToControl(command)
        let object = try JSONSerialization.jsonObject(with: Data(reply.utf8)) as? [String: Any]
        return try #require(object, "\(command) replied \(reply)", sourceLocation: sourceLocation)
    }

    @Test func keysListEachTracksKeysApartEvenAtTheSameTime() async throws {
        makeClip()
        let keys = try #require(try await json("keys")["keys"] as? [[String: Any]])
        let atStart = keys.filter { $0["time"] as? Double == 0 }
        #expect(Set(atStart.compactMap { $0["track"] as? String }) == ["camera", "shape"])
        #expect(Set(atStart.compactMap { $0["id"] as? String }).count == 2)

        // What a key holds beyond its settings: the turntable's turn, on the key that starts it.
        let camera = keys.filter { $0["track"] as? String == "camera" }
        #expect(camera.map { $0["turns"] as? Int } == [1, 0])
        #expect(camera.first?["easing"] as? String == "steady")
        #expect(camera.first?["outHandle"] is NSNull)

        // A row narrows the list, and an id read here names the same key later.
        let shape = try #require(try await json("keys shape")["keys"] as? [[String: Any]])
        #expect(shape.map { $0["time"] as? Double } == [0, 4])
        let id = try #require(shape[1]["id"] as? String)
        #expect(id == state.timeline.track(.shape).keys[1].id.uuidString.lowercased())
        let byID = try await json("key show id:\(id.prefix(8)) fractal.scale")
        #expect(byID["row"] as? String == "shape")
        #expect(byID["time"] as? Double == 4)
    }

    @Test func keyShowGivesAKeysOwnSettingsUnderASceneFilesNames() async throws {
        makeClip()
        undoManager.asOneEvent { state.addKey(in: .track(.sky)) }  // at 0 s, where the loop left the cursor

        let shape = try await json("key show shape@4")
        let key = try #require((shape["keys"] as? [[String: Any]])?.first)
        let settings = try #require(key["settings"] as? [String: Any])
        #expect(Array(settings.keys) == ["fractal"])
        #expect((settings["fractal"] as? [String: Any])?["scale"] as? Double == 3)

        // A Sky key's settings are saved without `lighting`; read back, they sit where a scene
        // file and `patch` have them, and the Lights track's sun isn't among them.
        let sky = try await json("key show sky@0")
        let skySettings = try #require((sky["keys"] as? [[String: Any]])?.first?["settings"] as? [String: Any])
        let lighting = try #require(skySettings["lighting"] as? [String: Any])
        #expect(lighting["skyBrightness"] != nil)
        #expect(lighting["sunAzimuth"] == nil)
        #expect(skySettings["ground"] != nil)

        // Every track's key at a moment, each answering for the paths it holds.
        let all = try await json("key show all@0 fractal.scale camera.yaw")
        let values = try #require(all["keys"] as? [[String: Any]]).reduce(into: [String: [String]]()) {
            $0[$1["track"] as? String ?? "", default: []] += Array(($1["values"] as? [String: Any] ?? [:]).keys)
        }
        #expect(values == ["camera": ["camera.yaw"], "shape": ["fractal.scale"], "sky": []])
    }

    @Test func aKeyThatIsntThereIsRefusedWithWhatIs() async {
        makeClip()
        #expect(await state.respondToControl("key show shape@2")
                == "error: no shape key at 2 s (its keys are at 0, 4)")
        #expect(await state.respondToControl("key show lens@0") == "error: no lens key at 0 s (it has no keys)")
        #expect(await state.respondToControl("key show id:zzzz").hasPrefix("error: 'id:zzzz' doesn't name a key"))
        #expect(await state.respondToControl("key show id:00000000").hasPrefix("error: no key's id starts with"))
        #expect(await state.respondToControl("key show shape@4 fractal.scael").hasPrefix("error: nothing at 'fractal.scael'"))
        #expect(await state.respondToControl("key show all@0 material.roughness")
                == "error: nothing at 'material.roughness' in the keys there (camera, shape)")
    }

    @Test func evalGivesTheSceneAVideoShowsAndMovesNothing() async throws {
        makeClip()
        state.markSaved()
        state.autoKey = false
        state.currentTime = 2
        setScale(2.9)  // a tweak not keyed: on screen, in no video
        let before = state.document

        let reply = try await json("eval 1 fractal.scale camera.yaw")
        let values = try #require(reply["values"] as? [String: Any])
        let played = state.document.playingScene(at: 1)
        #expect(values["fractal.scale"] as? Double == played.fractal.scale)
        #expect(values["camera.yaw"] as? Double == played.camera.yaw)
        // Between the keys, and a tenth of the turn round.
        #expect(played.fractal.scale > 2 && played.fractal.scale < 3)
        #expect(played.camera.yaw != state.timeline.track(.camera).keys[0].scene.camera.yaw)

        // At the cursor it is still the timeline's value, not the tweak the window shows.
        let atCursor = try #require(try await json("eval 2 fractal.scale")["values"] as? [String: Any])
        #expect(atCursor["fractal.scale"] as? Double == 2.5)
        #expect(state.scene.fractal.scale == 2.9)
        let info = try await json("timeline info")
        #expect((info["notInVideo"] as? [String: Any])?["tweaksNotKeyed"] as? [String] == ["shape"])

        #expect(state.currentTime == 2)
        #expect(state.document == before)
        #expect(state.hasUnkeyedPreview)
        #expect(state.hasUnsavedChanges == false)

        // A number is written as it was set, the shortest way that reads back the same.
        #expect(await state.respondToControl("eval 2 fractal.scale").contains("\"fractal.scale\": 2.5\n"))
        state.currentTime = 4
        setScale(1.716)  // on the key there
        #expect(await state.respondToControl("key show shape@4 fractal.scale").contains("\"fractal.scale\": 1.716\n"))
        #expect(await state.respondToControl("eval 0 fractal.scale").contains("\"fractal.scale\": 2\n"))

        // With no path, the whole scene; past the end, refused.
        let whole = try #require(try await json("eval 0")["scene"] as? [String: Any])
        #expect(whole["material"] != nil && whole["camera"] != nil)
        #expect(await state.respondToControl("eval 11").hasPrefix("error: 11 s is past the clip's end"))
    }

    @Test func previewCommitKeysOnlyTheTracksWithATweakAsOneUndoStep() async {
        makeClip()
        state.autoKey = false
        state.currentTime = 2
        #expect(await state.respondToControl("preview commit").hasPrefix("error: no tweak is waiting"))

        setScale(2.9)
        let cameraKeys = state.timeline.track(.camera).keys
        // No undo group opened here: `AppState` opens one per step, so one undo is one step.
        #expect(await state.respondToControl("preview commit") == "ok preview commit shape at 2 s")
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 2, 4])
        #expect(state.timeline.track(.shape).keys[1].scene.fractal.scale == 2.9)
        #expect(state.timeline.track(.camera).keys == cameraKeys)
        #expect(state.hasUnkeyedPreview == false)
        undoManager.undo()
        #expect(state.timeline.track(.shape).keys.map(\.time) == [0, 4])

        state.currentTime = 3
        setScale(2.2)
        #expect(await state.respondToControl("preview discard") == "ok preview discard shape")
        #expect(state.hasUnkeyedPreview == false)
        #expect(state.timeline.track(.shape).keys.count == 2)
        #expect(await state.respondToControl("preview discard") == "ok preview discard (no tweak was waiting)")
    }

    @Test func theCursorTransportAndStripAnswerToCommands() async throws {
        #expect(await state.respondToControl("play") == "error: nothing to play: the timeline has no keys")
        makeClip()

        // The time is read back as set, not rounded to hundredths.
        _ = await state.respondToControl("time 1.2345")
        #expect(await state.respondToControl("time") == "time=1.2345")

        // A jump along one track lands on its key and selects it; where there is none, it says so.
        #expect(await state.respondToControl("go next shape") == "ok go next time=4 on-key=true")
        #expect(state.selectedKeyRow == .track(.shape))
        #expect(await state.respondToControl("go next shape") == "error: no shape key after 4 s")
        #expect(await state.respondToControl("go end") == "ok go end time=10 on-key=true")
        #expect(await state.respondToControl("go start sky").hasPrefix("error: usage: go"))

        // Selecting names a row the strip may not be showing: it is shown first.
        state.timelineView.showsLanes = false
        #expect(await state.respondToControl("key select placement@0").hasPrefix("error: no placement key"))
        #expect(await state.respondToControl("key select shape@4") == "ok key select shape@4")
        #expect(state.currentTime == 4)
        #expect(state.selectedKeyRow == .track(.shape))
        #expect(await state.respondToControl("key select camera@10") == "ok key select lane:camera@10")
        let selection = try #require(try await json("timeline info")["selection"] as? [String: Any])
        #expect(selection["row"] as? String == "lane:camera")
        #expect(selection["id"] as? String == state.timeline.track(.camera).keys[1].id.uuidString.lowercased())

        #expect(await state.respondToControl("lane close shape")
                == "ok lane close shape rows=all,lane:camera,lane:shape")
        #expect(await state.respondToControl("lane open camera").hasPrefix("error: usage: lane open|close"))

        // The length never ends before the last key, and the reply says what was stored.
        #expect(await state.respondToControl("length 6")
                == "ok length 10 (asked 6: it can't end before its last key)")
        #expect(await state.respondToControl("length 12") == "ok length 12")
        #expect(await state.respondToControl("length") == "length=12")
        #expect(await state.respondToControl("length 0.5").hasPrefix("error: usage: length"))

        #expect(await state.respondToControl("camera-path straight") == "ok camera-path straight")
        #expect(state.timeline.cameraPath == .straight)
        #expect(await state.respondToControl("loop off") == "ok loop off")
        #expect(state.loops == false)

        _ = await state.respondToControl("time 3")
        #expect(await state.respondToControl("play") == "ok play from 3 s")
        // A second into playing from the Shape key at 4 s (the clock set back, not waited for):
        // the cursor reads the clock and no key counts as selected or as under it, though the
        // cursor itself is still on that key.
        _ = await state.respondToControl("pause")
        _ = await state.respondToControl("time 4")
        state.playback = Playback(startTime: 4, startInstant: .now - .seconds(1))
        let playing = try await json("timeline info")
        #expect(playing["playing"] as? Bool == true)
        #expect(playing["selection"] is NSNull)
        #expect(try #require(playing["cursor"] as? Double) > 4)
        #expect(playing["onKey"] as? Bool == false)
        #expect(await state.respondToControl("pause").hasPrefix("ok pause at "))
        #expect(state.isPlaying == false)

        // The ruler's zoom lives in the strip: without the strip there is nothing to zoom.
        #expect(await state.respondToControl("zoom in") == "error: the timeline strip isn't showing: 'timeline on' first")
    }
}
