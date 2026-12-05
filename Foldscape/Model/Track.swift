import Foundation

/// One track of the timeline (step 37a): a group of settings with keys of its own, so the camera
/// can move on one schedule while the colors change on another. Which settings each track holds
/// is `TrackSetting.all`. The strip shows the eight tracks as five lanes (`Lane`, step 38a); lanes are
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

        var settings: [TrackSetting] { TrackSetting.all.filter { $0.track == self } }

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
    }

    let name: Name
    /// In time order.
    var keys: [Key] = []

    /// Where `time` falls: between key `index` and the next, `t` of the way after easing. Nil
    /// at or before the first key and at or after the last, where the end key holds.
    func segment(at time: Double) -> (index: Int, t: Double)? {
        guard let first = keys.first, let last = keys.last, time > first.time, time < last.time else { return nil }
        // The last key at or before `time`; there is always a later one (time < last.time).
        let i = keys.lastIndex { $0.time <= time }!
        let from = keys[i], to = keys[i + 1]
        let u = (time - from.time) / (to.time - from.time)
        return (i, Timeline.shaped(u, leaving: from.easing, arriving: to.easing))
    }

    /// The track's settings at `time` (in a scene whose other settings mean nothing): the end
    /// keys before the first and after the last, between two keys their blend. Nil with no keys.
    /// `cameraYaw` is the camera's turn at a time, which a light that follows the camera in one
    /// key and not the next needs (`Light.blend`).
    func scene(at time: Double, cameraYaw: (Double) -> Double) -> SceneModel? {
        guard let first = keys.first, let last = keys.last else { return nil }
        guard let (i, t) = segment(at: time) else { return time <= first.time ? first.scene : last.scene }
        let from = keys[i], to = keys[i + 1]
        return SceneModel.blend(from.scene, to.scene, t,
                                cameraYaws: (cameraYaw(from.time), cameraYaw(to.time), cameraYaw(time)))
    }

    /// The key within half a gap of `time`.
    func keyIndex(at time: Double) -> Int? {
        keys.firstIndex { abs($0.time - time) <= Timeline.minimumGap / 2 }
    }

    /// Puts `key` in its place in time.
    mutating func insert(_ key: Key) {
        keys.insert(key, at: keys.firstIndex { $0.time > key.time } ?? keys.count)
    }
}

nonisolated extension UUID {
    /// A key id worked out from an old whole-scene key's and a track, the same on every load, so
    /// a converted timeline compares equal to itself converted again (old video folders resume:
    /// `VideoFolder.contents(comparedWith:timeline:live:)`). Within one track every old key's id
    /// stays different.
    init(convertedFrom id: UUID, track: Track.Name) {
        var bytes = id.uuid
        bytes.15 ^= UInt8(Track.Name.allCases.firstIndex(of: track)! + 1)
        self.init(uuid: bytes)
    }
}
