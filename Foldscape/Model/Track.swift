import Foundation
import simd

/// One track of the timeline: a group of settings with keys of its own, so the camera
/// can move on one schedule while the colors change on another. Which settings each track holds
/// is `TrackSetting.all`. The strip shows the eight tracks as five lanes (`Lane`); lanes are
/// display only and never stored.
///
/// A key holds its whole track: keying the sun's height also pins its turn and color at that
/// moment. In return each track blends with the existing rules (`Blend.swift`), which work on
/// whole parts (docs/research/timeline-lanes.md, "The design").
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Track: Equatable {
    /// The order is the file's and the strip's.
    enum Name: String, CaseIterable, Codable {
        case camera, placement, shape, surface, lights, sky, lens, post

        var settings: [TrackSetting] { Self.settingsByTrack[self] ?? [] }
        /// Grouped once (grouping keeps `TrackSetting.all`'s order): every frame copies each track.
        private static let settingsByTrack = Dictionary(grouping: TrackSetting.all, by: \.track)

        /// The one track holding every one of `paths` (`TrackSetting.track(of:)`): an inspector
        /// section's, from the paths its heading is marked with. Nil if they name no
        /// setting or more than one track.
        static func holding(_ paths: [String]) -> Name? {
            let tracks = Set(paths.map { TrackSetting.track(of: $0) })
            return tracks.count == 1 ? tracks.first! : nil
        }

        /// On screen: a track row's label, the key tooltips' headings, the inspector headings'
        /// ◀ ◆ ▶, and the mixer's weights and its note on the picture.
        var title: String {
            switch self {
            case .camera: "Camera"
            case .placement: "Placement"
            case .shape: "Shape"
            case .surface: "Surface"
            case .lights: "Lights"
            case .sky: "Sky"
            case .lens: "Lens"
            case .post: "Post"
            }
        }

        /// The tracks whose keys can add whole turns on the way to the next key (`Key.turns`).
        var canTurn: Bool { self == .camera || self == .placement }

        /// `scene` with every setting outside this track at its default, so two keys of the track
        /// compare equal exactly when the track's settings do.
        func isolated(_ scene: SceneModel) -> SceneModel {
            var isolated = SceneModel()
            copy(from: scene, into: &isolated)
            return isolated
        }

        /// Writes this track's settings of `source` into `target`.
        func copy(from source: SceneModel, into target: inout SceneModel) {
            for setting in settings { setting.copy(source, &target) }
        }
    }

    struct Key: Equatable, Identifiable {
        /// Saved, so a key keeps its identity through save and open (undo keeps cameras by it).
        var id = UUID()
        /// Seconds from the start.
        var time: Double
        var easing = Timeline.Easing.steady
        /// The track's settings at this key; every other setting is at its default
        /// (`Name.isolated`).
        var scene: SceneModel
        /// Whole turns added on the way to the next key, so two keys make a perfect
        /// spin: the Camera track's about its orbit (yaw), the Placement track's about the world's
        /// up axis through the shape's middle. Positive turns anticlockwise seen from above (yaw
        /// going up); negative the other way. Only those two tracks use it, and a track's last
        /// key, with nothing after it, keeps 0.
        var turns = 0
        /// Optional incoming cubic Bézier timing handle arriving from the previous key. Nil uses
        /// `easing` directly (and is omitted from saved files). A track's first key keeps nil.
        var inHandle: CurveHandle? = nil
        /// Optional outgoing cubic Bézier timing handle leaving toward the next key. Nil uses
        /// `easing` directly (and is omitted from saved files). A track's last key or Hold key keeps nil.
        var outHandle: CurveHandle? = nil

        static let turnsRange: ClosedRange<Int> = -20...20
    }

    let name: Name
    /// In time order.
    var keys: [Key] = []

    /// Where `time` falls: between key `index` and the next, `t` of the way after easing. Nil
    /// at or before the first key and at or after the last, where the end key holds.
    func segment(at time: Double) -> (index: Int, t: Double)? {
        guard let first = keys.first, let last = keys.last, time > first.time, time < last.time else { return nil }
        // The last key at or before `time`; there is always a later one (time < last.time).
        let i = firstIndex(after: time) - 1
        let from = keys[i], to = keys[i + 1]
        let u = (time - from.time) / (to.time - from.time)
        return (i, Timeline.shaped(u, leaving: from.easing, arriving: to.easing,
                                   outHandle: from.outHandle, inHandle: to.inHandle))
    }

    /// The track's settings at `time` (in a scene whose other settings mean nothing): the end
    /// keys before the first and after the last, between two keys their blend. Nil with no keys.
    /// `lightFrame` is the view at a time (the camera, and the shape's placed middle), which a
    /// light held one way in one key and another way in the next needs (`Light.blend`): the
    /// Lights track passes it, and without it the keys' own are used. The Sky track passes it
    /// too, for a fog that scales with the camera in one key and not in the next (`Fog.blend`,
    /// step 88), and it is asked only between two such keys: the Sky track's keys hold no
    /// camera of their own. `sunIsLit` is for the Sky track, which holds
    /// the sun's halo but not the sun's switch (the Lights track's): whether the sun is lit at
    /// a time, so a halo keyed where the sun is off doesn't blend into one where it is lit
    /// (`Lighting.blend`). A key's own switch is the default's and means nothing there.
    func scene(at time: Double, lightFrame: ((Double) -> Light.Frame)? = nil,
               sunIsLit: ((Double) -> Bool)? = nil) -> SceneModel? {
        guard let first = keys.first, let last = keys.last else { return nil }
        guard let (i, t) = segment(at: time) else { return time <= first.time ? first.scene : last.scene }
        let from = keys[i], to = keys[i + 1]
        var (fromScene, toScene) = (from.scene, to.scene)
        // Only where the two differ: lit or dark at both keys, the halo blends as it is.
        if let sunIsLit, case let (fromLit, toLit) = (sunIsLit(from.time), sunIsLit(to.time)), fromLit != toLit {
            (fromScene.lighting.sunIsOn, toScene.lighting.sunIsOn) = (fromLit, toLit)
        }
        // Working the view out costs a camera at three times: not for a Sky stretch that
        // doesn't read it.
        let readsTheView = name != .sky
            || fromScene.lighting.fog.scalesWithCamera != toScene.lighting.fog.scalesWithCamera
        var mix = SceneModel.blend(fromScene, toScene, t, lightFrames: readsTheView ? lightFrame.map {
            ($0(from.time), $0(to.time), $0(time))
        } : nil)
        // Whole turns change nothing at the ends, so the keys stay exact.
        if from.turns != 0, t > 0, t < 1 { mix.turn(by: Double(from.turns) * 360 * t, in: name) }
        return mix
    }

    /// On the Lights track: whether the sun is lit at `time`. At a key (or within half a gap
    /// of one), and before the first or after the last, that key's switch; between two keys, lit as soon as either has it,
    /// since the sun fades in or out over the whole way (`Light.blend`). Nil with no keys.
    func sunIsLit(at time: Double) -> Bool? {
        guard let first = keys.first, let last = keys.last else { return nil }
        // A key of this moment first: keys of one moment can sit a few milliseconds apart,
        // and a time just past a key would otherwise count as already on the way to the next.
        if let k = keyIndex(at: time) { return keys[k].scene.lighting.sunIsOn }
        guard let (i, t) = segment(at: time) else {
            return (time <= first.time ? first : last).scene.lighting.sunIsOn
        }
        let (from, to) = (keys[i].scene.lighting.sunIsOn, keys[i + 1].scene.lighting.sunIsOn)
        return t <= 0 ? from : t >= 1 ? to : from || to
    }

    /// Whether anything moves between key `k` and the one before: their settings differ, or
    /// the one before turns on the way.
    func moves(into k: Int) -> Bool {
        k > 0 && (keys[k].scene != keys[k - 1].scene || keys[k - 1].turns != 0)
    }

    /// The key within half a gap of `time`: the first, should two be that close.
    func keyIndex(at time: Double) -> Int? {
        // The first key not more than half a gap before `time` is the only one that can be it.
        // The test itself stays `isSameMoment`'s, so a key exactly half a gap away counts as before.
        var low = 0, high = keys.count
        while low < high {
            let middle = (low + high) / 2
            if keys[middle].time < time, !Timeline.isSameMoment(keys[middle].time, time) { low = middle + 1 } else { high = middle }
        }
        return low < keys.count && Timeline.isSameMoment(keys[low].time, time) ? low : nil
    }

    /// The place of the first key later than `time` (`keys.count` if none). By halving: the
    /// keys are in time order, and a clip can hold thousands (one by one from an end, the
    /// searches here were a fifth of a redraw's time on a 973-key-time clip).
    private func firstIndex(after time: Double) -> Int {
        var low = 0, high = keys.count
        while low < high {
            let middle = (low + high) / 2
            if keys[middle].time <= time { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// Whether a key comes before `time`, not counting one within half a gap (the one the cursor
    /// is on). Reads the track's first key alone (they are in time order), without merging
    /// moments, so it is cheap enough for an inspector heading at drag rate.
    func hasKey(before time: Double) -> Bool { keys.first.map { $0.time < time - Timeline.minimumGap / 2 } ?? false }

    /// Whether a key comes after `time`, as above.
    func hasKey(after time: Double) -> Bool { keys.last.map { $0.time > time + Timeline.minimumGap / 2 } ?? false }

    /// Puts `key` in its place in time. Inside a stretch that turns, the turns are shared
    /// between the two new stretches (`splitTurns`), so the motion stays as it was.
    /// `yawTurned`: for a Camera key on the smooth path, how far the camera has turned there since
    /// the key before (`Timeline.smoothYawTurned`), which a track can't know by itself.
    mutating func insert(_ key: Key, yawTurned: Double? = nil) {
        var key = key
        if let (i, t) = segment(at: key.time), keys[i].turns != 0 {
            (keys[i].turns, key.turns) = splitTurns(after: i, at: t, into: key.scene, yawTurned: yawTurned)
        }
        let place = keys.firstIndex { $0.time > key.time } ?? keys.count
        keys.insert(key, at: place)
        // Nothing arrives along a curve after a Hold (`canArrive`): the next key's in-handle
        // goes, as when Hold is set on a key already there (`Timeline.setEasing`).
        if key.easing == .hold, place + 1 < keys.count { keys[place + 1].inHandle = nil }
    }

    /// Whether key `k`'s in-handle counts: there is a key before it, and that key doesn't Hold.
    func canArrive(at k: Int) -> Bool { k > 0 && keys[k - 1].easing != .hold }

    /// Whether key `k`'s out-handle counts: there is a key after it, and this key doesn't Hold.
    func canLeave(at k: Int) -> Bool { k + 1 < keys.count && keys[k].easing != .hold }

    /// Removes key `k`. Its turns join the key before's, so a spin across it keeps its whole
    /// turns; a key left last gets 0, with nothing to turn towards.
    mutating func removeKey(at k: Int) {
        if k > 0, k + 1 < keys.count {
            keys[k - 1].turns = (keys[k - 1].turns + keys[k].turns).clamped(to: Key.turnsRange)
        }
        keys.remove(at: k)
        if !keys.isEmpty {
            keys[0].inHandle = nil
            if k < keys.count, k > 0, keys[k - 1].easing == .hold {
                keys[k].inHandle = nil
            }
            keys[keys.count - 1].turns = 0
            keys[keys.count - 1].outHandle = nil
        }
    }

    /// The turns of key `i` and of a new key `middle` put `t` of the way (after easing) to the
    /// next. The old stretch turned some angle (its short way plus its whole turns); each new
    /// stretch takes the whole turns that bring its own short way closest to its share of that
    /// angle, so a key added as played keeps the spin (on the smooth camera path the curve through
    /// one more key bends a little differently, but no turn is lost or moved). On the Camera track
    /// the angle is the yaw's, whose share is `yawTurned` on the smooth path and grows evenly
    /// otherwise; on the Placement track the turn about the up axis (`Rotation.upTurn`), whose share
    /// is measured on the blend at `t` (between differently tilted keys it doesn't grow evenly).
    func splitTurns(after i: Int, at t: Double, into middle: SceneModel,
                    yawTurned: Double? = nil) -> (before: Int, middle: Int) {
        let from = keys[i], to = keys[i + 1]
        let shortWay: (SceneModel, SceneModel) -> Double = name == .camera
            ? { remainder($1.camera.yaw - $0.camera.yaw, 360) }
            : { Rotation.upTurn(from: $0.placement.rotation, to: $1.placement.rotation) }
        let spin = 360 * Double(from.turns)
        let whole = shortWay(from.scene, to.scene) + spin
        let played = name == .camera ? shortWay(from.scene, to.scene) * t
            : shortWay(from.scene, SceneModel.blend(from.scene, to.scene, t))
        let covered = yawTurned ?? (played + spin * t)
        // Held to what a key can store: near the end of a spin at the limit, a key facing the
        // other way would take one turn more, which the next load would clamp away.
        func wholeTurns(covering angle: Double, shortWay: Double) -> Int {
            Int(((angle - shortWay) / 360).rounded()).clamped(to: Key.turnsRange)
        }
        return (wholeTurns(covering: covered, shortWay: shortWay(from.scene, middle)),
                wholeTurns(covering: whole - covered, shortWay: shortWay(middle, to.scene)))
    }
}

nonisolated extension SceneModel {
    /// Turned on by `degrees` in track `name`'s own way (`Track.Key.turns`): the camera's
    /// orbit, or the shape about the world's up axis through its middle. Other tracks don't turn.
    mutating func turn(by degrees: Double, in name: Track.Name) {
        switch name {
        case .camera:
            camera.yaw = remainder(camera.yaw + degrees, 360)
        case .placement:
            let spin = simd_quatd(angle: degrees * .pi / 180, axis: SIMD3(0, 1, 0))
            placement.rotation = Rotation.degrees(of: spin * Rotation.quaternion(degrees: placement.rotation))
        default:
            break
        }
    }
}

nonisolated extension UUID {
    /// The id of copy number `copy` of a key that shares `id` with another
    /// (`Timeline.clamped()`): the same on every load.
    init(copy: UInt32, of id: UUID) {
        var bytes = id.uuid
        bytes.0 ^= UInt8(truncatingIfNeeded: copy >> 24)
        bytes.1 ^= UInt8(truncatingIfNeeded: copy >> 16)
        bytes.2 ^= UInt8(truncatingIfNeeded: copy >> 8)
        bytes.3 ^= UInt8(truncatingIfNeeded: copy)
        self.init(uuid: bytes)
    }
}
