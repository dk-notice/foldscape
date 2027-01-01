import Foundation
import Testing
@testable import Foldscape

/// The timeline's tracks (step 37a): the track list covers every setting once, each track plays
/// on its own, and the file stores tracks by name.
@Suite(.tags(.model))
nonisolated struct TrackTests {
    // MARK: The track list

    /// Copying one track from `changed` into `other` changes exactly that track's settings, and the
    /// tracks together change every setting. A setting added to the model and left out of
    /// `TrackSetting.all` fails here.
    @Test func everySettingIsInExactlyOneTrack() throws {
        let changed = EverySettingTests.changed, other = EverySettingTests.other
        let otherSettings = try EverySettingTests.settings(of: other)
        let all = Set(EverySettingTests.differences(try EverySettingTests.settings(of: changed), otherSettings))
        var seen: [String: Track.Name] = [:]
        for name in Track.Name.allCases {
            var scene = other
            name.copy(from: changed, into: &scene)
            for path in EverySettingTests.differences(try EverySettingTests.settings(of: scene), otherSettings) {
                #expect(seen[path] == nil, "\(path) is in both \(seen[path]!) and \(name)")
                seen[path] = name
            }
        }
        let missing = all.subtracting(seen.keys).sorted()
        #expect(missing.isEmpty, "In no track (add to TrackSetting.all): \(missing)")
        var whole = SceneModel()
        for name in Track.Name.allCases { name.copy(from: changed, into: &whole) }
        #expect(whole == changed)
    }

    @Test func settingNamesAreTheScenesOwnAndUnique() throws {
        let names = TrackSetting.all.map(\.name)
        #expect(Set(names).count == names.count)
        // Each name is a key of the scene's or the lighting's JSON.
        let scene = try EverySettingTests.settings(of: EverySettingTests.changed).keys
        for name in names {
            #expect(scene.contains { $0 == name || $0.hasPrefix(name + ".") || $0.hasPrefix("lighting." + name) },
                    "\(name) is not a setting of the scene")
        }
    }

    // MARK: Playing

    /// A timeline whose tracks have keys at different times, which only a file can make until
    /// step 37b: the camera keyed at 0, 2 and 4 s, the material at 1 and 3 s.
    static func twoSchedules() throws -> Timeline {
        var cameraFar = SceneModel(), colourB = SceneModel()
        cameraFar.camera.distance = 12
        colourB.material = SceneModelTests.edited.material
        func key(_ time: Double, _ scene: SceneModel, settings: [String]) throws -> [String: Any] {
            let json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(scene)) as? [String: Any])
            return ["time": time, "settings": json.filter { settings.contains($0.key) }]
        }
        let file: [String: Any] = ["format": SceneFile.format, "version": 2, "scene": [:], "timeline": ["tracks": [
            "camera": [try key(0, SceneModel(), settings: ["camera"]), try key(2, cameraFar, settings: ["camera"]),
                       try key(4, SceneModel(), settings: ["camera"])],
            "surface": [try key(1, SceneModel(), settings: ["material"]), try key(3, colourB, settings: ["material"])],
        ]]]
        return try SceneFile.contents(from: JSONSerialization.data(withJSONObject: file)).timeline
    }

    @Test func eachTrackPlaysOnItsOwn() throws {
        let timeline = try Self.twoSchedules()
        let live = SceneModelTests.edited
        #expect(timeline.moments.map(\.time) == [0, 1, 2, 3, 4])
        // At 2 s the camera is on its key while the colors are halfway between theirs.
        let atTwo = timeline.scene(at: 2, over: live)
        #expect(atTwo.camera.distance == 12)
        #expect(atTwo.material == Material.blend(SceneModel().material, SceneModelTests.edited.material, 0.5))
        // Tracks with no keys show the live scene.
        #expect(atTwo.fractal == live.fractal && atTwo.lighting == live.lighting && atTwo.post == live.post)
        #expect(timeline.untracked(live).fractal == live.fractal && timeline.untracked(live).material == Material())
    }

    /// The sun's halo is keyed on the Sky track and the sun's switch on the Lights track. The
    /// halo still follows the sun: between a key where the sun is off and one where it is lit,
    /// it keeps the lit key's strength and size, as in the mixer
    /// (`MixerTests.settingsOfAnEffectOffAtOneEndStayTheOtherEndsOwn`), instead of growing
    /// out of numbers the dark key never showed.
    @Test func theHaloBetweenTwoKeysFollowsTheSunsSwitchOnTheLightsTrack() {
        var dark = SceneModel(), lit = SceneModel()
        dark.lighting.sunIsOn = false; dark.lighting.haloStrength = 8; dark.lighting.haloSize = 40
        lit.lighting.haloStrength = 1; lit.lighting.haloSize = 10
        for (first, last) in [(dark, lit), (lit, dark)] {
            var timeline = Timeline(length: 4)
            _ = timeline.addKey(first, at: 0)
            _ = timeline.addKey(last, at: 4)
            let between = timeline.scene(at: 1, over: SceneModel()).lighting
            #expect(between.sunIsOn && between.haloStrength == 1 && between.haloSize == 10)
            #expect(timeline.scene(at: 0, over: SceneModel()).lighting == first.lighting)
            #expect(timeline.scene(at: 4, over: SceneModel()).lighting == last.lighting)
        }
        // Sky keys set while the sun is fading in are both seen lit, and blend as they are.
        var timeline = Timeline(length: 4)
        _ = timeline.addKey(dark, at: 0, in: [.lights])
        _ = timeline.addKey(lit, at: 4, in: [.lights])
        _ = timeline.addKey(dark, at: 1, in: [.sky])
        _ = timeline.addKey(lit, at: 3, in: [.sky])
        #expect(timeline.scene(at: 2, over: SceneModel()).lighting.haloStrength == 4.5)
        // Keys of one moment can sit a few milliseconds apart: a Sky key just after the dark
        // Lights key is still that moment's, and dark.
        var apart = Timeline(length: 4)
        _ = apart.addKey(dark, at: 2, in: [.lights])
        _ = apart.addKey(lit, at: 4, in: [.lights])
        apart.insertKey(Track.Key(time: 2 + Timeline.minimumGap / 4, scene: Track.Name.sky.isolated(dark)), into: .sky)
        _ = apart.addKey(lit, at: 4, in: [.sky])
        #expect(apart.scene(at: 3, over: SceneModel()).lighting.haloStrength == 1)
        // With no Lights keys the live scene's sun counts, the same at both keys.
        var skyOnly = Timeline(length: 4)
        _ = skyOnly.addKey(dark, at: 0, in: [.sky])
        _ = skyOnly.addKey(lit, at: 4, in: [.sky])
        #expect(skyOnly.scene(at: 2, over: dark).lighting.haloStrength == 4.5)
    }

    /// Deleting the only key of a track leaves its settings in the live scene, so the picture stays.
    @Test func aTrackLeftWithoutKeysKeepsItsSettings() throws {
        var document = SceneDocument(timeline: try Self.twoSchedules())
        let before = document.scene(at: 1)
        // The moment at 3 s holds only the material's second key; then 1 s holds its first.
        document.deleteKey(at: 3)
        document.deleteKey(at: 1)
        #expect(document.timeline.track(.surface).keys.isEmpty)
        #expect(document.scene(at: 1) == before)
        #expect(document.liveScene.material == before.material)
    }

    /// On a key, an edit writes the tracks keyed there and adds a key only to a track it changed
    /// (orbiting on a Camera-only key adds nothing to the others), with the moment's easing.
    @Test func anEditOnAKeyAddsKeysOnlyWhereItChangesSomething() throws {
        var document = SceneDocument(timeline: try Self.twoSchedules())
        document.timeline.setEasing(.ease, ofMomentAt: 2)  // the Camera key at 2 s
        var orbited = document.scene(at: 2)
        orbited.camera.yaw += 40
        document = document.editing(orbited, at: 2, autoKey: true)
        #expect(document.timeline.track(.camera).keys.map(\.time) == [0, 2, 4])
        #expect(document.timeline.track(.surface).keys.map(\.time) == [1, 3])
        #expect(document.timeline.track(.shape).keys.isEmpty)
        #expect(document.scene(at: 2) == orbited)

        var recolored = document.scene(at: 2)
        recolored.material.roughness = 0.2
        document = document.editing(recolored, at: 2, autoKey: true)
        let surface = document.timeline.track(.surface).keys
        #expect(surface.map(\.time) == [1, 2, 3] && surface[1].easing == .ease)
        #expect(document.timeline.track(.shape).keys.isEmpty)
        #expect(document.scene(at: 2) == recolored)
    }

    @Test func addingAtAMomentTakesItsEasing() throws {
        var timeline = try Self.twoSchedules()
        timeline.setEasing(.hold, ofMomentAt: 1)  // the Surface key at 1 s
        timeline.addKey(SceneModel(), at: 1)
        for name in Track.Name.allCases { #expect(timeline.track(name).keys.first { $0.time == 1 }?.easing == .hold) }
    }

    // MARK: Files

    @Test func aKeyIsSavedWithOnlyItsTracksSettings() throws {
        var timeline = Timeline()
        timeline.addKey(EverySettingTests.changed, at: 1)
        let json = try #require(try JSONSerialization.jsonObject(with: SceneFile.data(for: SceneModel(), timeline: timeline)) as? [String: Any])
        let timelineObject = try #require(json["timeline"] as? [String: Any])
        let tracks = try #require(timelineObject["tracks"] as? [String: [[String: Any]]])
        #expect(Set(tracks.keys) == Set(Track.Name.allCases.map(\.rawValue)))
        for name in Track.Name.allCases {
            let trackKeys = try #require(tracks[name.rawValue])
            let firstSettings = try #require(trackKeys.first?["settings"] as? [String: Any])
            let saved = Set(firstSettings.keys)
            #expect(saved == Set(name.settings.map(\.name)))
        }
        #expect(json["version"] as? Int == SceneFile.currentVersion)
        let read = try SceneFile.contents(from: SceneFile.data(for: SceneModel(), timeline: timeline)).timeline
        #expect(read == timeline)
    }

    /// Only a file with keys says version 2, so older Foldscapes still open presets and pictures.
    @Test func aFileWithoutKeysKeepsVersionOne() throws {
        let json = try #require(try JSONSerialization.jsonObject(with: SceneFile.data(for: SceneModel(), timeline: Timeline(length: 20))) as? [String: Any])
        #expect(json["version"] as? Int == SceneFile.versionWithoutKeys)
    }

    // MARK: Inserting a key

    /// A Hold key put in front of a key with a custom in-handle clears that handle, as setting
    /// Hold on an existing key does: nothing arrives along a curve after a Hold, and the hidden
    /// handle came back when the Hold was changed later.
    @Test func aHoldKeyInsertedBeforeAKeyClearsItsInHandle() {
        var track = Track(name: .surface)
        track.keys = [Track.Key(time: 0, scene: SceneModel()),
                      Track.Key(time: 4, scene: SceneModel(), inHandle: CurveHandle(dx: 0.3, dy: 0.8))]
        track.insert(Track.Key(time: 2, easing: .hold, scene: SceneModel()))
        #expect(track.keys.map(\.time) == [0, 2, 4])
        #expect(track.keys[2].inHandle == nil)
        // A key that doesn't hold leaves it.
        track.keys[2].inHandle = CurveHandle(dx: 0.3, dy: 0.8)
        track.insert(Track.Key(time: 3, scene: SceneModel()))
        #expect(track.keys[3].inHandle != nil)
    }

    /// A key added near the end of the longest spin, facing the other way, would need a 21st
    /// turn: it is held to the range a file can store, so the session and a reopened file agree.
    @Test func turnsSharedWithANewKeyStayInRange() {
        var start = SceneModel(), far = SceneModel(), back = SceneModel()
        start.camera.yaw = 0
        far.camera.yaw = 170
        back.camera.yaw = -170
        var track = Track(name: .camera)
        track.keys = [Track.Key(time: 0, scene: start, turns: Track.Key.turnsRange.upperBound),
                      Track.Key(time: 4, scene: far)]
        track.insert(Track.Key(time: 3.96, scene: back))
        #expect(track.keys.allSatisfy { Track.Key.turnsRange.contains($0.turns) })
        #expect(track.keys[0].turns == Track.Key.turnsRange.upperBound)
    }

    // MARK: Finding a key

    /// `keyIndex(at:)`, `segment(at:)` and the two `hasKey`s search by halving, since a clip can
    /// hold thousands of keys: each must answer as a look through every key does, at a key,
    /// half a gap either side of one (where "the same moment" ends), between keys and off
    /// both ends, on tracks of no, one, two and many keys.
    @Test func aKeyIsFoundByHalvingWhereALookThroughEveryKeyFindsIt() {
        let gap = Timeline.minimumGap
        var mismatches: [String] = []
        for count in [0, 1, 2, 3, 64, 65] {
            var track = Track(name: .camera)
            // Uneven spacing, two of them as close as keys may be.
            track.keys = (0..<count).map { Track.Key(time: 1 + Double($0) * 0.37 + ($0 % 5 == 4 ? gap - 0.37 : 0), scene: SceneModel()) }
                .sorted { $0.time < $1.time }
            let keys = track.keys
            var probes: [Double] = [-1, 0, 1000]
            for key in keys {
                probes += [key.time, key.time - gap / 2, key.time + gap / 2, key.time.nextDown, key.time.nextUp,
                           (key.time - gap / 2).nextDown, (key.time + gap / 2).nextUp, key.time + 0.1]
            }
            for time in probes {
                if track.keyIndex(at: time) != keys.firstIndex(where: { Timeline.isSameMoment($0.time, time) }) {
                    mismatches.append("keyIndex, \(count) keys, \(time)")
                }
                let inside = keys.count > 1 && time > keys[0].time && time < keys[keys.count - 1].time
                if track.segment(at: time)?.index != (inside ? keys.lastIndex { $0.time <= time } : nil) {
                    mismatches.append("segment, \(count) keys, \(time)")
                }
                if track.hasKey(before: time) != keys.contains(where: { $0.time < time - gap / 2 })
                    || track.hasKey(after: time) != keys.contains(where: { $0.time > time + gap / 2 }) {
                    mismatches.append("hasKey, \(count) keys, \(time)")
                }
            }
        }
        #expect(mismatches.isEmpty, "\(mismatches.prefix(5))")
    }
}
