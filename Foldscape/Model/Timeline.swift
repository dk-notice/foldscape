import Foundation

/// The animation: eight tracks of keys along a time line in seconds (step 37a; before it, step
/// 12d's keys each held the whole scene). Each track plays on its own: between two of its keys
/// its settings are their blend (`SceneModel.blend`, rules in `Blend.swift`), and each key's
/// easing only reshapes how fast that blend runs. A track with no keys takes the live scene's
/// settings (`scene(at:over:)`). Which settings each track holds: `TrackSetting.all`.
///
/// Until step 38's lanes the strip shows one mark per `Moment`, a time where any track has a key;
/// moving, easing or deleting it acts on every track's key there.
///
/// Saved in scene files beside the scene, like the mixer (`SceneFile`); presets and rendered
/// images stay single scenes. Where the cursor is (the current time) is a viewing choice in
/// `AppState`, not part of the timeline.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Timeline: Equatable {
    /// How the picture passes through a key. Shown by the key's shape in the strip.
    enum Easing: String, Codable, CaseIterable {
        /// Through the key at an even speed (a diamond).
        case steady
        /// Slows to a stop at the key and speeds up again (an hourglass).
        case ease
        /// Stays as the key until the next one, then jumps (a circle).
        case hold
    }

    /// A time where at least one track has a key: one mark on today's strip. Its id and easing
    /// are those of the first track's key there (in `Track.Name` order).
    struct Moment: Equatable, Identifiable {
        var id: UUID
        var time: Double
        var easing: Easing
    }

    /// One per `Track.Name`, in that order.
    private(set) var tracks: [Track] = Track.Name.allCases.map { Track(name: $0) }
    /// How long the animation runs, in seconds: the ruler's span and where playback stops.
    var length: Double = 10 {
        didSet { length = allowedLength(length) }
    }

    /// How the camera travels through its keys (`CameraPath.swift`).
    var cameraPath = CameraPath.smooth

    static let lengthRange: ClosedRange<Double> = 1...3600
    /// Keys can't sit closer than this: one frame at 60 frames a second, roughly.
    static let minimumGap = 0.02

    var isEmpty: Bool { tracks.allSatisfy(\.keys.isEmpty) }

    init(length: Double = 10, cameraPath: CameraPath = .smooth) {
        self.cameraPath = cameraPath
        self.length = 10
        self.length = allowedLength(length)  // observers don't run in init
    }

    func track(_ name: Track.Name) -> Track { tracks[Self.place(of: name)] }

    private static func place(of name: Track.Name) -> Int { Track.Name.allCases.firstIndex(of: name)! }

    /// Inside `lengthRange` and long enough for the last key.
    private func allowedLength(_ length: Double) -> Double {
        // (A key past the longest length only comes from a file, and `clamped()` pulls it back.)
        let lastKey = tracks.compactMap(\.keys.last?.time).max() ?? 0
        let shortest = lastKey.clamped(to: Self.lengthRange)
        return length.isFinite ? length.clamped(to: shortest...Self.lengthRange.upperBound) : max(10, shortest)
    }

    // MARK: The picture at a time

    /// The scene at `time`: each track with keys gives its settings there (`Track.scene(at:)`),
    /// the camera on a curve through its keys when the path is smooth; every other setting is
    /// `live`'s, the live scene.
    func scene(at time: Double, over live: SceneModel) -> SceneModel {
        var scene = live
        // Only lights use the camera's turn (`Light.blend`), so only their track pays for it.
        let cameraYaw = { (time: Double) in camera(at: time)?.yaw ?? live.camera.yaw }
        for track in tracks where track.name != .camera {
            let yaw = track.name == .lights ? cameraYaw : { _ in 0 }
            if let value = track.scene(at: time, cameraYaw: yaw) { track.name.copy(from: value, into: &scene) }
        }
        if let camera = camera(at: time) { scene.camera = camera }
        return scene
    }

    /// The Camera track's camera at `time`, nil without camera keys. A light that follows the
    /// camera turns with this, smooth path included.
    func camera(at time: Double) -> OrbitCamera? {
        let track = track(.camera)
        guard let straight = track.scene(at: time, cameraYaw: { _ in 0 })?.camera else { return nil }
        // With three keys or more (two give the same straight line); the ends stay exact.
        guard cameraPath == .smooth, track.keys.count > 2, let (i, t) = track.segment(at: time), t > 0, t < 1
        else { return straight }
        // Eased time, so Ease and Hold shape the curve's speed as they shape a blend.
        let from = track.keys[i].time, to = track.keys[i + 1].time
        return smoothCamera(at: from + t * (to - from), after: i)
    }

    /// How far the blend has got, `u` being the share of the time between the two keys. A hold
    /// waits for the next key; ease at an end means no speed there (a quadratic, or smoothstep
    /// with ease at both). Exactly 0 and 1 at the ends, so each key is shown exactly.
    static func shaped(_ u: Double, leaving: Easing, arriving: Easing) -> Double {
        let u = u.clamped(to: 0...1)
        if leaving == .hold { return u < 1 ? 0 : 1 }
        switch (leaving == .ease, arriving == .ease) {
        case (true, true): return u * u * (3 - 2 * u)
        case (true, false): return u * u
        case (false, true): return 1 - (1 - u) * (1 - u)
        case (false, false): return u
        }
    }

    // MARK: Moments

    /// Every time where a track has a key, in order. Keys of different tracks within half a gap
    /// of each other are one moment.
    var moments: [Moment] {
        let keys = tracks.flatMap(\.keys).enumerated()
            .sorted { ($0.element.time, $0.offset) < ($1.element.time, $1.offset) }.map(\.element)
        var moments: [Moment] = []
        for key in keys where moments.last.map({ key.time - $0.time > Self.minimumGap / 2 }) ?? true {
            moments.append(Moment(id: key.id, time: key.time, easing: key.easing))
        }
        return moments
    }

    /// The moment at `time`, give or take half a gap.
    func momentIndex(at time: Double) -> Int? {
        moments.firstIndex { abs($0.time - time) <= Self.minimumGap / 2 }
    }

    func index(of id: Moment.ID) -> Int? { moments.firstIndex { $0.id == id } }

    /// Where Previous Key goes from `time`: the last moment before it, or the start. One within
    /// half a gap counts as the one the cursor is on, so it is skipped.
    func previousKeyTime(before time: Double) -> Double {
        moments.last { $0.time < time - Self.minimumGap / 2 }?.time ?? 0
    }

    /// Where Next Key goes from `time`: the first moment after it, or the end.
    func nextKeyTime(after time: Double) -> Double {
        moments.first { $0.time > time + Self.minimumGap / 2 }?.time ?? length
    }

    // MARK: Edits

    /// A key in every track at `time` (inside 0…length) holding `scene`'s settings; at a moment
    /// already there, each track's key there takes them (a track without one gets one, with the
    /// moment's easing). A time too close to a neighbouring moment moves just far enough away.
    /// Returns the moment's time.
    @discardableResult
    mutating func addKey(_ scene: SceneModel, at time: Double, easing: Easing = .steady) -> Double {
        var time = time.clamped(to: 0...length), easing = easing
        let moments = moments
        if let m = momentIndex(at: time) {
            time = moments[m].time
            easing = moments[m].easing
        } else {
            let after = moments.firstIndex { $0.time > time } ?? moments.count
            let lower = after > 0 ? moments[after - 1].time + Self.minimumGap : 0
            let upper = after < moments.count ? moments[after].time - Self.minimumGap : length
            // Neighbours already closer than two gaps (a hand-edited file): stay where it is.
            if lower <= upper { time = time.clamped(to: lower...upper) }
        }
        for t in tracks.indices {
            let value = tracks[t].name.isolated(scene)
            if let k = tracks[t].keyIndex(at: time) {
                tracks[t].keys[k].scene = value
            } else {
                tracks[t].insert(Track.Key(time: time, easing: easing, scene: value))
            }
        }
        return time
    }

    /// Writes `scene`'s settings into every track's key at moment `index`. A track without a key
    /// there gets one (with the moment's easing) only if it is in `adding`.
    mutating func setScene(_ scene: SceneModel, ofMomentAt index: Int, adding: [Track.Name]) {
        let moment = moments[index]
        for t in tracks.indices {
            let value = tracks[t].name.isolated(scene)
            if let k = tracks[t].keyIndex(at: moment.time) {
                tracks[t].keys[k].scene = value
            } else if adding.contains(tracks[t].name) {
                tracks[t].insert(Track.Key(time: moment.time, easing: moment.easing, scene: value))
            }
        }
    }

    /// Removes every track's key at moment `index`.
    mutating func removeMoment(at index: Int) {
        let time = moments[index].time
        for t in tracks.indices { tracks[t].keys.removeAll { abs($0.time - time) <= Self.minimumGap / 2 } }
    }

    /// Moves every track's key at moment `index` in time. It stops `minimumGap` short of the
    /// neighbouring moments (keys never pass each other) and inside 0…length.
    mutating func retimeMoment(at index: Int, to time: Double) {
        let moments = moments
        let lower = index > 0 ? moments[index - 1].time + Self.minimumGap : 0
        let upper = index + 1 < moments.count ? moments[index + 1].time - Self.minimumGap : length
        // Neighbours already closer than two gaps (a hand-edited file): stay where it is.
        guard lower <= upper else { return }
        let old = moments[index].time, new = time.clamped(to: lower...upper)
        for t in tracks.indices {
            if let k = tracks[t].keyIndex(at: old) { tracks[t].keys[k].time = new }
        }
    }

    /// Every track's key at moment `index` takes `easing`.
    mutating func setEasing(_ easing: Easing, ofMomentAt index: Int) {
        let time = moments[index].time
        for t in tracks.indices {
            if let k = tracks[t].keyIndex(at: time) { tracks[t].keys[k].easing = easing }
        }
    }

    /// Each Camera key that is also in `other` (same id) takes its camera from there. Undo uses
    /// this: cameras are never undone (`AppState`), except that a key that comes back brings its own.
    mutating func keepCameras(from other: Timeline) {
        let c = Self.place(of: .camera)
        for k in tracks[c].keys.indices {
            if let theirs = other.tracks[c].keys.first(where: { $0.id == tracks[c].keys[k].id }) {
                tracks[c].keys[k].scene.camera = theirs.scene.camera
            }
        }
    }

    /// The settings of `live` in the tracks with no keys (every other setting at its default):
    /// the part of the live scene this timeline shows.
    func untracked(_ live: SceneModel) -> SceneModel {
        var scene = SceneModel()
        for track in tracks where track.keys.isEmpty { track.name.copy(from: live, into: &scene) }
        return scene
    }
}

// MARK: Saving and loading

/// Saved as each track's keys under its name, holding only that track's settings; a track with
/// no keys isn't written. Example:
///
///     "timeline": { "length": 10, "cameraPath": "smooth",
///       "tracks": { "camera": [ { "id": "…", "time": 0, "easing": "ease",
///                                 "settings": { "camera": { … } } }, … ],
///                   "lights": [ { …, "settings": { "sunAzimuth": 40, "lights": [ … ], … } } ] } }
///
/// Files from before step 37a hold whole-scene keys instead (`"keys"`), converted on load
/// (`Timeline+OldFiles.swift`).
nonisolated extension Timeline: Codable {
    private enum CodingKeys: String, CodingKey {
        case length, cameraPath, tracks, keys
    }

    private enum KeyCodingKeys: String, CodingKey {
        case id, time, easing, settings
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(length, forKey: .length)
        try c.encode(cameraPath, forKey: .cameraPath)
        var tracksContainer = c.nestedContainer(keyedBy: TrackSetting.FileKey.self, forKey: .tracks)
        for track in tracks where !track.keys.isEmpty {
            var keysContainer = tracksContainer.nestedUnkeyedContainer(forKey: TrackSetting.FileKey(track.name.rawValue))
            for key in track.keys {
                var k = keysContainer.nestedContainer(keyedBy: KeyCodingKeys.self)
                try k.encode(key.id, forKey: .id)
                try k.encode(key.time, forKey: .time)
                try k.encode(key.easing, forKey: .easing)
                var settings = k.nestedContainer(keyedBy: TrackSetting.FileKey.self, forKey: .settings)
                for setting in track.name.settings { try setting.encode(key.scene, &settings) }
            }
        }
    }

    /// A field missing from a saved file keeps its default; an unknown track (from a newer
    /// version) is skipped.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(length: 10,
                  // An unknown path (from a newer version) falls back to smooth.
                  cameraPath: (try? c.decodeIfPresent(CameraPath.self, forKey: .cameraPath)) ?? .smooth)
        if c.contains(.tracks) {
            let tracksContainer = try c.nestedContainer(keyedBy: TrackSetting.FileKey.self, forKey: .tracks)
            for t in tracks.indices where tracksContainer.contains(TrackSetting.FileKey(tracks[t].name.rawValue)) {
                var keysContainer = try tracksContainer.nestedUnkeyedContainer(forKey: TrackSetting.FileKey(tracks[t].name.rawValue))
                while !keysContainer.isAtEnd {
                    let k = try keysContainer.nestedContainer(keyedBy: KeyCodingKeys.self)
                    var key = Track.Key(id: try k.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
                                        time: try k.decodeIfPresent(Double.self, forKey: .time) ?? 0,
                                        // An unknown easing (from a newer version) falls back to steady.
                                        easing: (try? k.decodeIfPresent(Easing.self, forKey: .easing)) ?? .steady,
                                        scene: SceneModel())
                    if k.contains(.settings) {
                        let settings = try k.nestedContainer(keyedBy: TrackSetting.FileKey.self, forKey: .settings)
                        for setting in tracks[t].name.settings { try setting.decode(settings, &key.scene) }
                    }
                    tracks[t].keys.append(key)
                }
                tracks[t].keys.sort { $0.time < $1.time }
            }
        } else if let old = try c.decodeIfPresent([WholeSceneKey].self, forKey: .keys) {
            tracks = Self.converted(old)
        }
        // Directly, not through `didSet`, which an initializer doesn't run.
        length = allowedLength(try c.decodeIfPresent(Double.self, forKey: .length) ?? 10)
    }

    /// Every key's settings made safe to draw; in each track times inside the allowed range and
    /// in order, at least `minimumGap` apart (two keys at one time would divide by zero on the
    /// smooth camera path); the length long enough for the last key. Keys pushed past the end are
    /// dropped: only a hand-edited file holds thousands of keys crammed at the end.
    func clamped() -> Timeline {
        var timeline = self
        for t in tracks.indices {
            var keys = tracks[t].keys.map {
                var key = $0
                key.time = $0.time.isFinite ? $0.time.clamped(to: 0...Self.lengthRange.upperBound) : 0
                key.scene = $0.scene.clamped()
                return key
            }.sorted { $0.time < $1.time }
            for i in keys.indices.dropFirst() {
                keys[i].time = max(keys[i].time, keys[i - 1].time + Self.minimumGap)
            }
            keys.removeAll { $0.time > Self.lengthRange.upperBound }
            timeline.tracks[t].keys = keys
        }
        // Looks like a no-op, but assigning `length` runs its `didSet`, which keeps it inside
        // `lengthRange` and long enough for the last key. The keys have just changed, so it has
        // to run again here.
        timeline.length = length
        return timeline
    }
}
