import Foundation
import Testing
@testable import Foldscape

/// The timeline's tracks (step 37a): the track list covers every setting once, each track plays
/// on its own, the file stores tracks by name, and old whole-scene timelines convert so that they
/// play exactly as before and old video folders still resume.
@Suite(.tags(.model))
@MainActor
struct TrackTests {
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
        recolored.material.foldAmount = 0.1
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

    // MARK: Old files

    /// Keys at 0…8 s that differ in some tracks only, with easings, a hold, a light that starts
    /// following the camera, and stretches where a track stands still.
    static func oldKeys() -> [(time: Double, easing: Timeline.Easing, scene: SceneModel)] {
        var scenes = (0..<5).map { _ in SceneModel() }
        for (i, yaw) in [-120.0, -60, 10, 10, 80].enumerated() { scenes[i].camera.yaw = yaw }
        scenes[3].camera.distance = 3
        scenes[2].material = SceneModelTests.edited.material
        scenes[3].material = SceneModelTests.edited.material
        scenes[4].fractal.scale = 2.2
        for i in 2..<5 { scenes[i].lighting.sunFollowsCamera = true; scenes[i].lighting.sunAzimuth = 30 }
        scenes[1].lighting.lights = [Light(kind: .directional, azimuth: 50, elevation: 20)]
        scenes[2].lighting.lights = [Light(kind: .directional, azimuth: 70, elevation: 20, followsCamera: true)]
        let easings: [Timeline.Easing] = [.ease, .steady, .hold, .ease, .steady]
        return (0..<5).map { (Double($0) * 2, easings[$0], scenes[$0]) }
    }

    @Test(arguments: Timeline.CameraPath.allCases)
    func aConvertedClipPlaysAsBefore(path: Timeline.CameraPath) throws {
        let old = OldTimeline(keys: Self.oldKeys(), cameraPath: path)
        let timeline = try old.converted()
        #expect(timeline.track(.camera).keys.count == 5)
        // The scale changes only at the last key: the two keys standing still between are dropped.
        #expect(timeline.track(.shape).keys.map(\.time) == [0, 6, 8])
        #expect(timeline.track(.post).keys.count == 1)
        try Self.expectSamePictures(timeline, old)
    }

    /// The gallery's fly-around clip (a file from before step 37a): five Camera keys, one key in
    /// every other track, and every frame of a 24 fps video as before.
    @Test func theFlyAroundClipConvertsAndPlaysAsBefore() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appending(path: "Gallery/Fly-around clip.foldscape")
        let data = try Data(contentsOf: url)
        let timeline = try SceneFile.contents(from: data).timeline
        #expect(timeline.track(.camera).keys.count == 5)
        for name in Track.Name.allCases where name != .camera { #expect(timeline.track(name).keys.count == 1) }
        try Self.expectSamePictures(timeline, try OldTimeline(file: data))
    }

    /// Every frame at 24 fps over the clip, each setting within rounding (1e-9) of the old one's.
    static func expectSamePictures(_ timeline: Timeline, _ old: OldTimeline) throws {
        for frame in 0...Int(timeline.length * 24) {
            let time = Double(frame) / 24
            let new = try EverySettingTests.settings(of: timeline.scene(at: time, over: SceneModel()))
            let before = try EverySettingTests.settings(of: old.scene(at: time))
            let differ = Set(new.keys).union(before.keys).filter { !Self.isClose(new[$0], before[$0]) }.sorted()
            #expect(differ.isEmpty, "At \(time) s: \(differ)")
        }
    }

    static func isClose(_ a: NSObject?, _ b: NSObject?) -> Bool {
        if a == b { return true }
        if let a = a as? NSNumber, let b = b as? NSNumber { return abs(a.doubleValue - b.doubleValue) < 1e-9 }
        if let a = a as? [NSNumber], let b = b as? [NSNumber], a.count == b.count {
            return zip(a, b).allSatisfy { abs($0.doubleValue - $1.doubleValue) < 1e-9 }
        }
        return false
    }

    /// Loading the same old file twice gives equal timelines, ids included, so an old video
    /// folder (its timeline saved in the old form) is still recognised as the same video.
    @Test func anOldVideoFolderStillResumes() throws {
        let old = OldTimeline(keys: Self.oldKeys(), cameraPath: .smooth)
        let data = try old.fileData()
        #expect(try SceneFile.contents(from: data).timeline == SceneFile.contents(from: data).timeline)
        let timeline = try SceneFile.contents(from: data).timeline
        #expect(Set(timeline.track(.camera).keys.map(\.id)).isDisjoint(with: timeline.track(.shape).keys.map(\.id)))

        let url = FileManager.default.temporaryDirectory.appending(path: "TrackTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: url) }
        let folder = VideoFolder(url: url)
        let record = VideoFolder.Record(settings: VideoRenderSettings(), pixelSize: SIMD2(48, 32))
        try folder.prepare(record: record, timeline: Timeline(), scene: SceneModel())
        try data.write(to: folder.sceneURL)  // as a video before step 37a left it
        #expect(folder.contents(comparedWith: record, timeline: timeline, live: SceneModelTests.edited) == .sameVideo)
        var edited = timeline
        edited.length += 1
        #expect(folder.contents(comparedWith: record, timeline: edited) == .otherVideo)
    }
}

/// The timeline as it played before step 37a, kept here as the reference the conversion must
/// match: whole-scene keys blended pairwise, the camera on the smooth path, and a light that
/// follows the camera at one key only measured again from the smooth camera's turn.
struct OldTimeline {
    struct Key: Codable {
        var id = UUID()
        var time: Double
        var easing: Timeline.Easing
        var scene: SceneModel
    }

    private struct File: Codable {
        var length: Double
        var cameraPath: Timeline.CameraPath?
        var keys: [Key]
    }

    var keys: [Key]
    var length = 10.0
    var cameraPath = Timeline.CameraPath.smooth

    init(keys: [(time: Double, easing: Timeline.Easing, scene: SceneModel)], cameraPath: Timeline.CameraPath) {
        self.keys = keys.map { Key(time: $0.time, easing: $0.easing, scene: $0.scene) }
        self.cameraPath = cameraPath
    }

    /// The old timeline in a scene file, read as the old Foldscape read it (clamped).
    init(file data: Data) throws {
        // Hand-made files (the gallery's) may leave ids out; nothing here compares them.
        struct SavedKey: Decodable { var time: Double; var easing: Timeline.Easing?; var scene: SceneModel }
        struct SavedTimeline: Decodable { var length: Double; var cameraPath: Timeline.CameraPath?; var keys: [SavedKey] }
        struct Envelope: Decodable { var timeline: SavedTimeline }
        let file = try JSONDecoder().decode(Envelope.self, from: data).timeline
        keys = file.keys.map { Key(time: $0.time, easing: $0.easing ?? .steady, scene: $0.scene.clamped()) }
        length = file.length
        cameraPath = file.cameraPath ?? .smooth
    }

    func fileData() throws -> Data {
        let file = File(length: length, cameraPath: cameraPath, keys: keys)
        let timeline = try JSONSerialization.jsonObject(with: JSONEncoder().encode(file))
        let envelope: [String: Any] = ["format": SceneFile.format, "version": 1, "scene": [:], "timeline": timeline]
        return try JSONSerialization.data(withJSONObject: envelope)
    }

    func converted() throws -> Timeline { try SceneFile.contents(from: fileData()).timeline }

    func scene(at time: Double) -> SceneModel {
        guard let first = keys.first, let last = keys.last, time > first.time else { return keys[0].scene }
        guard time < last.time else { return last.scene }
        let i = keys.lastIndex { $0.time <= time }!
        let from = keys[i], to = keys[i + 1]
        let t = Timeline.shaped((time - from.time) / (to.time - from.time), leaving: from.easing, arriving: to.easing)
        var scene = SceneModel.blend(from.scene, to.scene, t)
        if cameraPath == .smooth, keys.count > 2, t > 0, t < 1 {
            let straightYaw = scene.camera.yaw
            scene.camera = smoothCamera(at: from.time + t * (to.time - from.time), after: i)
            let turn = straightYaw - scene.camera.yaw
            func reaimed(_ light: Light, _ a: Light, _ b: Light) -> Light {
                guard a.followsCamera != b.followsCamera, light.followsCamera else { return light }
                var light = light
                light.azimuth = remainder(light.azimuth + turn, 360)
                return light
            }
            scene.lighting.sun = reaimed(scene.lighting.sun, from.scene.lighting.sun, to.scene.lighting.sun)
            let lightsA = from.scene.lighting.lights, lightsB = to.scene.lighting.lights
            for index in scene.lighting.lights.indices where index < lightsA.count && index < lightsB.count
                && lightsA[index].kind == lightsB[index].kind {
                scene.lighting.lights[index] = reaimed(scene.lighting.lights[index], lightsA[index], lightsB[index])
            }
        }
        return scene
    }

    private func smoothCamera(at time: Double, after i: Int) -> OrbitCamera {
        let range = max(0, i - 1)...min(keys.count - 1, i + 2)
        let times = range.map { keys[$0].time }
        let cameras = range.map { keys[$0].scene.camera }
        let j = i - range.lowerBound
        func curve(_ values: [Double]) -> Double {
            MonotoneCubic.value(times: times, values: values, segment: j, at: time)
        }
        var yaws = cameras.map(\.yaw)
        for k in stride(from: j + 1, to: yaws.count, by: 1) {
            yaws[k] = yaws[k - 1] + remainder(cameras[k].yaw - cameras[k - 1].yaw, 360)
        }
        for k in stride(from: j - 1, through: 0, by: -1) {
            yaws[k] = yaws[k + 1] - remainder(cameras[k + 1].yaw - cameras[k].yaw, 360)
        }
        return OrbitCamera(target: SIMD3(curve(cameras.map(\.target.x)), curve(cameras.map(\.target.y)),
                                         curve(cameras.map(\.target.z))),
                           distance: exp(curve(cameras.map { log($0.distance) })),
                           yaw: remainder(curve(yaws), 360),
                           pitch: curve(cameras.map(\.pitch)),
                           fieldOfView: curve(cameras.map(\.fieldOfView)))
    }
}
