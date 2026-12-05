import Foundation

/// The animation (step 12d): keys along a time line in seconds, each holding a whole scene,
/// camera included. Between two keys the picture is their blend (`SceneModel.blend`, rules in
/// `Blend.swift`); each key's easing only reshapes how fast that blend runs, never what it blends.
///
/// Saved in scene files beside the scene, like the mixer (`SceneFile`); presets and rendered
/// images stay single scenes. Where the cursor is (the current time) is a viewing choice in
/// `AppState`, not part of the timeline.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Timeline: Codable, Equatable {
    /// How the picture passes through a key. Shown by the key's shape in the strip.
    enum Easing: String, Codable, CaseIterable {
        /// Through the key at an even speed (a diamond).
        case steady
        /// Slows to a stop at the key and speeds up again (an hourglass).
        case ease
        /// Stays as the key until the next one, then jumps (a circle).
        case hold
    }

    struct Key: Codable, Equatable, Identifiable {
        /// Saved, so a key keeps its identity through save and open (the strip tracks keys by it).
        var id = UUID()
        /// Seconds from the start.
        var time: Double
        var easing = Easing.steady
        var scene: SceneModel
    }

    /// In time order, no two closer than `minimumGap`.
    private(set) var keys: [Key] = []
    /// How long the animation runs, in seconds: the ruler's span and where playback stops.
    var length: Double = 10 {
        didSet { length = allowedLength(length) }
    }

    /// How the camera travels through the keys (`CameraPath.swift`).
    var cameraPath = CameraPath.smooth

    static let lengthRange: ClosedRange<Double> = 1...3600
    /// Keys can't sit closer than this: one frame at 60 frames a second, roughly.
    static let minimumGap = 0.02

    var isEmpty: Bool { keys.isEmpty }

    init(keys: [Key] = [], length: Double = 10, cameraPath: CameraPath = .smooth) {
        self.keys = keys.sorted { $0.time < $1.time }
        self.cameraPath = cameraPath
        self.length = 10
        self.length = allowedLength(length)  // observers don't run in init
    }

    /// Inside `lengthRange` and long enough for the last key.
    private func allowedLength(_ length: Double) -> Double {
        // (A key past the longest length only comes from a file, and `clamped()` pulls it back.)
        let shortest = (keys.last?.time ?? 0).clamped(to: Self.lengthRange)
        return length.isFinite ? length.clamped(to: shortest...Self.lengthRange.upperBound) : max(10, shortest)
    }

    // MARK: The picture at a time

    /// The scene at `time`: before the first key the first key, after the last the last, between
    /// two keys their blend, the camera on a curve through all the keys when the path is smooth.
    /// Nil with no keys (the live scene is the picture then).
    func scene(at time: Double) -> SceneModel? {
        guard let first = keys.first, let last = keys.last else { return nil }
        guard time > first.time else { return first.scene }
        guard time < last.time else { return last.scene }
        // The last key at or before `time`; there is always a later one (time < last.time).
        let i = keys.lastIndex { $0.time <= time }!
        let from = keys[i], to = keys[i + 1]
        let u = (time - from.time) / (to.time - from.time)
        let t = Self.shaped(u, leaving: from.easing, arriving: to.easing)
        var scene = SceneModel.blend(from.scene, to.scene, t)
        // With three keys or more (two give the same straight line); the ends stay exact.
        if cameraPath == .smooth, keys.count > 2, t > 0, t < 1 {
            // Eased time, so Ease and Hold shape the curve's speed as they shape a blend.
            let straightYaw = scene.camera.yaw
            scene.camera = smoothCamera(at: from.time + t * (to.time - from.time), after: i)
            // Keys that differ in "follows camera" blend a light in the world and then measure
            // it from the straight camera's turn (step 21a); measure it from this one instead.
            let turn = straightYaw - scene.camera.yaw
            let lightsA = from.scene.lighting.lights, lightsB = to.scene.lighting.lights
            scene.lighting.sun = Self.reaimed(scene.lighting.sun, from.scene.lighting.sun,
                                              to.scene.lighting.sun, turn: turn)
            for index in scene.lighting.lights.indices where index < lightsA.count && index < lightsB.count
                && lightsA[index].kind == lightsB[index].kind {
                scene.lighting.lights[index] = Self.reaimed(scene.lighting.lights[index], lightsA[index],
                                                            lightsB[index], turn: turn)
            }
        }
        return scene
    }

    /// A light blended between keys `a` and `b`, measured again after the camera turned by `turn`
    /// degrees off the straight blend (only when the keys differ in "follows camera").
    private static func reaimed(_ light: Light, _ a: Light, _ b: Light, turn: Double) -> Light {
        guard a.followsCamera != b.followsCamera, light.followsCamera else { return light }
        var light = light
        light.azimuth = remainder(light.azimuth + turn, 360)
        return light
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

    /// The key at `time`, give or take `tolerance` seconds.
    func keyIndex(at time: Double, tolerance: Double = minimumGap / 2) -> Int? {
        keys.firstIndex { abs($0.time - time) <= tolerance }
    }

    func index(of id: Key.ID) -> Int? { keys.firstIndex { $0.id == id } }

    /// Where Previous Key goes from `time`: the last key before it, or the start. A key within
    /// half a gap counts as the one the cursor is on, so it is skipped.
    func previousKeyTime(before time: Double) -> Double {
        keys.last { $0.time < time - Self.minimumGap / 2 }?.time ?? 0
    }

    /// Where Next Key goes from `time`: the first key after it, or the end.
    func nextKeyTime(after time: Double) -> Double {
        keys.first { $0.time > time + Self.minimumGap / 2 }?.time ?? length
    }

    // MARK: Edits

    /// Adds a key at `time` (inside 0…length), or replaces the scene of the key already there.
    /// Returns the key's index. A time too close to a neighbour moves just far enough away.
    @discardableResult
    mutating func addKey(_ scene: SceneModel, at time: Double, easing: Easing = .steady) -> Int {
        let time = time.clamped(to: 0...length)
        if let i = keyIndex(at: time) {
            keys[i].scene = scene
            return i
        }
        let i = keys.firstIndex { $0.time > time } ?? keys.count
        keys.insert(Key(time: time, easing: easing, scene: scene), at: i)
        keys[i].time = allowedTime(for: i, time)
        return i
    }

    mutating func removeKey(at index: Int) {
        keys.remove(at: index)
    }

    /// Moves a key in time. It stops `minimumGap` short of its neighbours (keys never pass each
    /// other) and inside 0…length.
    mutating func retimeKey(at index: Int, to time: Double) {
        keys[index].time = allowedTime(for: index, time)
    }

    mutating func setEasing(_ easing: Easing, ofKeyAt index: Int) {
        keys[index].easing = easing
    }

    mutating func setScene(_ scene: SceneModel, ofKeyAt index: Int) {
        keys[index].scene = scene
    }

    /// Each key that is also in `other` (same id) takes its camera from there. Undo uses this:
    /// cameras are never undone (`AppState`), except that a key that comes back brings its own.
    mutating func keepCameras(from other: Timeline) {
        for i in keys.indices {
            if let j = other.index(of: keys[i].id) { keys[i].scene.camera = other.keys[j].scene.camera }
        }
    }

    /// The nearest time to `time` that keeps key `index` between its neighbours.
    func allowedTime(for index: Int, _ time: Double) -> Double {
        let lower = index > 0 ? keys[index - 1].time + Self.minimumGap : 0
        let upper = index + 1 < keys.count ? keys[index + 1].time - Self.minimumGap : length
        // Neighbours already closer than two gaps (a hand-edited file): stay where it is.
        guard lower <= upper else { return keys[index].time }
        return time.clamped(to: lower...upper)
    }
}

// MARK: Loading

nonisolated extension Timeline {
    /// A field missing from a saved file keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(keys: try c.decodeIfPresent([Key].self, forKey: .keys) ?? [],
                  length: try c.decodeIfPresent(Double.self, forKey: .length) ?? 10,
                  // An unknown path (from a newer version) falls back to smooth.
                  cameraPath: (try? c.decodeIfPresent(CameraPath.self, forKey: .cameraPath)) ?? .smooth)
    }

    /// Every key's scene made safe to draw, times inside the allowed range and in order, at least
    /// `minimumGap` apart (two keys at one time would divide by zero on the smooth camera path),
    /// the length long enough for the last key. Keys pushed past the end are dropped: only a
    /// hand-edited file holds thousands of keys crammed at the end.
    func clamped() -> Timeline {
        var keys = keys.map {
            var key = $0
            key.time = $0.time.isFinite ? $0.time.clamped(to: 0...Self.lengthRange.upperBound) : 0
            key.scene = $0.scene.clamped()
            return key
        }.sorted { $0.time < $1.time }
        for i in keys.indices.dropFirst() {
            keys[i].time = max(keys[i].time, keys[i - 1].time + Self.minimumGap)
        }
        keys.removeAll { $0.time > Self.lengthRange.upperBound }
        var timeline = self
        timeline.keys = keys
        // Looks like a no-op, but assigning `length` runs its `didSet`, which keeps it inside
        // `lengthRange` and long enough for the last key. The keys have just changed, so it has
        // to run again here.
        timeline.length = length
        return timeline
    }
}

nonisolated extension Timeline.Key {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        time = try c.decodeIfPresent(Double.self, forKey: .time) ?? 0
        // An unknown easing (from a newer version) falls back to steady.
        easing = (try? c.decodeIfPresent(Timeline.Easing.self, forKey: .easing)) ?? .steady
        scene = try c.decodeIfPresent(SceneModel.self, forKey: .scene) ?? SceneModel()
    }
}
