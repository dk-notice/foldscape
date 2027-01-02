import Foundation

/// The animation: eight tracks of keys along a time line in seconds. Each track plays on its
/// own: between two of its keys its settings are their blend (`SceneModel.blend`, rules in `Blend.swift`), and each key's
/// easing only reshapes how fast that blend runs. A track with no keys takes the live scene's
/// settings (`scene(at:over:)`). Which settings each track holds: `TrackSetting.all`.
///
/// The strip shows one mark per `Moment`, a time where a track has a key: on the All keys row for
/// every track, on a lane's row for its tracks (`Lane`). Moving, easing or deleting a mark acts on
/// the keys it stands for.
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

    /// A time where at least one track has a key: one mark on the strip's All keys row, or on a
    /// lane's row for that lane's tracks (`moments(in:)`).
    struct Moment: Equatable, Identifiable {
        var id: UUID
        var time: Double
        var easing: Easing
        /// False when every key here equals its track's key before it, and the key before adds
        /// no turns, so nothing moves on the way here (drawn hollow). A track's first key always
        /// counts as a change.
        var changes = true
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

    /// Whether two times are one moment: within half a gap, so a cursor a hair off a key is on it.
    static func isSameMoment(_ a: Double, _ b: Double) -> Bool { abs(a - b) <= minimumGap / 2 }

    var isEmpty: Bool { tracks.allSatisfy(\.keys.isEmpty) }
    /// Keys in all tracks together.
    var keyCount: Int { tracks.reduce(0) { $0 + $1.keys.count } }

    init(length: Double = 10, cameraPath: CameraPath = .smooth) {
        self.cameraPath = cameraPath
        self.length = 10
        self.length = allowedLength(length)  // observers don't run in init
    }

    func track(_ name: Track.Name) -> Track { tracks[Self.place(of: name)] }

    private static func place(of name: Track.Name) -> Int { order.firstIndex(of: name)! }
    /// Kept once: `allCases` builds a new array each time, and `track(_:)` runs many times a redraw.
    private static let order = Track.Name.allCases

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
    /// `live`'s, the live scene. `snapsToKeys`: a track with a key within half a gap of `time`
    /// gives exactly that key, the one an edit at `time` changes (`addKey`), even when it sits a
    /// few milliseconds off the others in its moment.
    func scene(at time: Double, over live: SceneModel, snapsToKeys: Bool = false) -> SceneModel {
        var scene = live
        func ownTime(of track: Track) -> Double {
            guard snapsToKeys, let k = track.keyIndex(at: time) else { return time }
            return track.keys[k].time
        }
        // Only lights use the view at a time (`Light.blend`), and the Sky track's fog between
        // a key that scales with the camera and one that doesn't (`Fog.blend`, step 88): only
        // those pay for it (`Track.scene(at:)` asks for it on the Sky track only then).
        // The camera at its time itself is worked out once: this runs every frame.
        let cameraTime = ownTime(of: track(.camera))
        let cameraNow = camera(at: cameraTime)
        let frame = lightFrame(over: live, knowing: (cameraTime, cameraNow))
        for track in tracks where track.name != .camera {
            if let value = track.scene(at: ownTime(of: track), lightFrame: track.name == .lights || track.name == .sky ? frame : nil,
                                       sunIsLit: sunIsLit(for: track)) {
                track.name.copy(from: value, into: &scene)
            }
        }
        if let cameraNow { scene.camera = cameraNow }
        return scene
    }

    /// The view at a time, for the Lights and Sky tracks (`Track.scene(at:)`): the Camera track's camera
    /// and the Placement track's position there, `live`'s where a track has no keys. `knowing`
    /// is a camera already worked out for one time.
    func lightFrame(over live: SceneModel, knowing known: (time: Double, camera: OrbitCamera?)? = nil)
        -> (Double) -> Light.Frame {
        let placement = track(.placement)
        return { time in
            let camera = (known?.time == time ? known?.camera : camera(at: time)) ?? live.camera
            let centre = (placement.scene(at: time)?.placement ?? live.placement).position
            return Light.Frame(camera: camera, centre: centre)
        }
    }

    /// For the Sky track, whose halo follows the sun's switch on the Lights track
    /// (`Track.scene(at:)`): whether the sun is lit at a time. Nil for any other track, and
    /// with no Lights keys, where the live scene's switch holds at every time.
    func sunIsLit(for track: Track) -> ((Double) -> Bool)? {
        guard track.name == .sky, track.keys.count > 1 else { return nil }
        let lights = self.track(.lights)
        guard !lights.keys.isEmpty else { return nil }
        return { lights.sunIsLit(at: $0) ?? true }
    }

    /// The Camera track's camera at `time`, nil without camera keys. A light that follows the
    /// camera turns with this, smooth path included.
    func camera(at time: Double) -> OrbitCamera? {
        let track = track(.camera)
        // With three keys or more (two give the same straight line); the ends stay exact.
        if cameraPath == .smooth, track.keys.count > 2, let (i, t) = track.segment(at: time), t > 0, t < 1 {
            // Eased time, so Ease and Hold shape the curve's speed as they shape a blend.
            let from = track.keys[i].time, to = track.keys[i + 1].time
            return smoothCamera(at: from + t * (to - from), after: i)
        }
        return track.scene(at: time)?.camera
    }

    /// How far the blend has got, `u` being the share of the time between the two keys. A hold
    /// waits for the next key; custom cubic Bézier handles (`outHandle` / `inHandle`) shape the
    /// curve directly when present; otherwise ease at an end means no speed there (a quadratic,
    /// or smoothstep with ease at both). Exactly 0 and 1 at the ends, so each key is shown exactly.
    static func shaped(_ u: Double, leaving: Easing, arriving: Easing,
                       outHandle: CurveHandle? = nil, inHandle: CurveHandle? = nil) -> Double {
        let u = u.clamped(to: 0...1)
        if leaving == .hold { return u < 1 ? 0 : 1 }
        if outHandle != nil || inHandle != nil {
            let p1 = outHandle ?? CurveHandle.standard(for: leaving)
            let p2 = inHandle ?? CurveHandle.standard(for: arriving)
            return CurveHandle.evaluate(u: u, outHandle: p1, inHandle: p2)
        }
        switch (leaving == .ease, arriving == .ease) {
        case (true, true): return u * u * (3 - 2 * u)
        case (true, false): return u * u
        case (false, true): return 1 - (1 - u) * (1 - u)
        case (false, false): return u
        }
    }

    // MARK: Moments

    /// Every time where one of `names` (every track unless given) has a key, in order: the marks
    /// of the All keys row, or of one lane's row (`Lane.tracks`). Keys of different tracks within
    /// half a gap of each other are one moment. Its id and easing are those of the first of its
    /// keys in `Track.Name` order.
    func moments(in names: [Track.Name] = Track.Name.allCases) -> [Moment] {
        moments(in: names, comparingKeys: true)
    }

    /// `moments(in:)`, with every moment's `changes` left true unless `comparingKeys`. Finding a
    /// moment by its time or id needs no `changes`, and that is what costs: it compares each
    /// key's whole scene with the one before. The lookups below run for every inspector row at
    /// every redraw (`SceneDocument.scene(at:)`), so they take the cheap list: with the full one
    /// they were over half of a scrub's main-thread time (step 68b-2).
    func moments(in names: [Track.Name], comparingKeys: Bool) -> [Moment] {
        // A key's fields are read in place: copying each key copies its scene.
        var marks: [Moment] = []
        for track in tracks where names.contains(track.name) {
            for k in track.keys.indices {
                marks.append(Moment(id: track.keys[k].id, time: track.keys[k].time, easing: track.keys[k].easing,
                                    changes: !comparingKeys || k == 0 || track.moves(into: k)))
            }
        }
        // In time order; keys at one time stay in track order (the order they were listed in).
        let ordered = marks.enumerated().sorted { ($0.element.time, $0.offset) < ($1.element.time, $1.offset) }
        var moments: [Moment] = []
        for (_, mark) in ordered {
            if let last = moments.last, mark.time - last.time <= Self.minimumGap / 2 {
                moments[moments.count - 1].changes = last.changes || mark.changes
            } else {
                moments.append(mark)
            }
        }
        return moments
    }

    /// Whether anything moves on the way to the moment of `names` at `time` (`Moment.changes`),
    /// asked for one moment: the keys it stands for are those from its time to half a gap later.
    private func changes(atMoment time: Double, in names: [Track.Name]) -> Bool {
        tracks.contains { track in
            names.contains(track.name) && track.keys.indices.contains { k in
                let offset = track.keys[k].time - time
                return offset >= 0 && offset <= Self.minimumGap / 2 && (k == 0 || track.moves(into: k))
            }
        }
    }

    /// The moments of every track: the All keys row.
    var moments: [Moment] { moments() }

    /// The moment of `names` at `time`, give or take half a gap.
    func momentIndex(at time: Double, in names: [Track.Name] = Track.Name.allCases) -> Int? {
        moments(in: names, comparingKeys: false).firstIndex { Self.isSameMoment($0.time, time) }
    }

    /// The moment itself, for callers that need its time or id rather than its place.
    func moment(at time: Double, in names: [Track.Name] = Track.Name.allCases) -> Moment? {
        guard var moment = moments(in: names, comparingKeys: false).first(where: { Self.isSameMoment($0.time, time) }) else {
            return nil
        }
        moment.changes = changes(atMoment: moment.time, in: names)
        return moment
    }

    func index(of id: Moment.ID, in names: [Track.Name] = Track.Name.allCases) -> Int? {
        moments(in: names, comparingKeys: false).firstIndex { $0.id == id }
    }

    /// Where Previous Key goes from `time`: the last moment before it, or the start. One within
    /// half a gap counts as the one the cursor is on, so it is skipped.
    func previousKeyTime(before time: Double) -> Double {
        previousKeyTime(before: time, in: Track.Name.allCases) ?? 0
    }

    /// Where Next Key goes from `time`: the first moment after it, or the end.
    func nextKeyTime(after time: Double) -> Double {
        nextKeyTime(after: time, in: Track.Name.allCases) ?? length
    }

    /// The last key of `names` before `time`, skipping one within half a gap (the one the cursor
    /// is on); nil if there is none. An inspector heading's ◀.
    func previousKeyTime(before time: Double, in names: [Track.Name]) -> Double? {
        moments(in: names, comparingKeys: false).last { $0.time < time - Self.minimumGap / 2 }?.time
    }

    /// The first key of `names` after `time`, as above; a heading's ▶.
    func nextKeyTime(after time: Double, in names: [Track.Name]) -> Double? {
        moments(in: names, comparingKeys: false).first { $0.time > time + Self.minimumGap / 2 }?.time
    }

    /// Whether anything changes in the clip: some track has a key that differs from the one
    /// before it (or turns on the way). What the inspector's "only animated" switch needs.
    var animatesAnything: Bool {
        tracks.contains { track in track.keys.indices.dropFirst().contains { track.moves(into: $0) } }
    }

    // MARK: Edits

    /// A key in each of `names` (every track unless given) at `time`, inside 0…length, holding
    /// `scene`'s settings. A track with a key there changes it. A new key takes `easing` if given,
    /// otherwise the easing of the moment already there (so its mark keeps its shape), otherwise
    /// that of the track's key before it, and Steady before the first. A time too close
    /// to a neighbouring moment moves just far enough away, or joins it where there is no room.
    /// Returns the key's time.
    @discardableResult
    mutating func addKey(_ scene: SceneModel, at time: Double, in names: [Track.Name] = Track.Name.allCases,
                         easing: Easing? = nil) -> Double {
        var time = time.clamped(to: 0...length), momentEasing: Easing?
        let moments = moments
        if let m = moments.firstIndex(where: { Self.isSameMoment($0.time, time) }) {
            time = moments[m].time
            momentEasing = moments[m].easing
        } else {
            let after = moments.firstIndex { $0.time > time } ?? moments.count
            let lower = after > 0 ? moments[after - 1].time + Self.minimumGap : 0
            let upper = after < moments.count ? moments[after].time - Self.minimumGap : length
            if lower <= upper {
                time = time.clamped(to: lower...upper)
            } else {
                // No room a gap from both sides (a key just inside the clip's end or start, or
                // neighbours crammed in a hand-edited file): join the nearest moment, which keeps
                // the gap `clamped()` would otherwise force open on the next load.
                let m = [after - 1, after].filter(moments.indices.contains)
                    .min { abs(moments[$0].time - time) < abs(moments[$1].time - time) }!
                time = moments[m].time
                momentEasing = moments[m].easing
            }
        }
        for t in tracks.indices where names.contains(tracks[t].name) {
            let value = tracks[t].name.isolated(scene)
            if let k = tracks[t].keyIndex(at: time) {
                tracks[t].keys[k].scene = value
            } else {
                let previous = tracks[t].keys.last { $0.time < time }?.easing ?? .steady
                insertKey(Track.Key(time: time, easing: easing ?? momentEasing ?? previous, scene: value), into: tracks[t].name)
            }
        }
        return time
    }

    /// Removes the keys of `names` (every track unless given) at their moment `index`.
    mutating func removeMoment(at index: Int, in names: [Track.Name] = Track.Name.allCases) {
        changeKeys(at: moments(in: names)[index].time, in: names) { $0.removeKey(at: $1) }
    }

    /// Removes every key of track `name`.
    mutating func removeKeys(of name: Track.Name) {
        tracks[Self.place(of: name)].keys.removeAll()
    }

    /// Replaces the keys of track `name` (used by Quick Loops and timeline actions in
    /// `Timeline+Actions.swift`). The caller supplies them sorted.
    mutating func setKeys(_ keys: [Track.Key], of name: Track.Name) {
        tracks[Self.place(of: name)].keys = keys
    }

    /// Inserts `key` into track `name` in time order, splitting any surrounding turns (`Track.insert`).
    mutating func insertKey(_ key: Track.Key, into name: Track.Name) {
        tracks[Self.place(of: name)].insert(key, yawTurned: name == .camera ? smoothYawTurned(at: key.time) : nil)
    }

    /// Updates the keys of track `name` in place.
    mutating func updateTrack(_ name: Track.Name, _ change: (inout Track) -> Void) {
        change(&tracks[Self.place(of: name)])
    }

    /// Moves the keys of `names` (every track unless given) at their moment `index` in time. They
    /// stop `minimumGap` short of those tracks' neighbouring keys (keys never pass each other) and
    /// stay inside 0…length. Within a gap of another track's key they join its moment, so two
    /// marks on the All keys row are never closer than a gap. Returns the keys' new time.
    @discardableResult
    mutating func retimeMoment(at index: Int, in names: [Track.Name] = Track.Name.allCases, to time: Double) -> Double {
        let moments = moments(in: names)
        let lower = index > 0 ? moments[index - 1].time + Self.minimumGap : 0
        let upper = index + 1 < moments.count ? moments[index + 1].time - Self.minimumGap : length
        let old = moments[index].time
        // Neighbours already closer than two gaps (a hand-edited file): stay where it is.
        guard lower <= upper else { return old }
        var new = time.clamped(to: lower...upper)
        // The keys of the tracks that stay: one of them may be at the old time, a moment these
        // keys shared, and is as much a neighbour as any other.
        let staying = Track.Name.allCases.filter { !names.contains($0) }
        let others = self.moments(in: staying, comparingKeys: false).map(\.time)
        if let near = others.min(by: { abs($0 - new) < abs($1 - new) }), abs(near - new) < Self.minimumGap {
            new = near.clamped(to: lower...upper)
        }
        changeKeys(at: old, in: names) { $0.keys[$1].time = new }
        return new
    }

    /// What a key of `names` dragged from `time` may snap to: the other tracks' keys (one it
    /// shared its moment with too) and its own tracks' other keys. Taken once when the drag
    /// begins: read again as the key moves, the list would hold the key's own last position.
    func snapTimes(forKeyAt time: Double, in names: [Track.Name]) -> [Double] {
        let others = Track.Name.allCases.filter { !names.contains($0) }
        return moments(in: others, comparingKeys: false).map(\.time)
            + moments(in: names, comparingKeys: false).map(\.time).filter { !Self.isSameMoment($0, time) }
    }

    /// The keys of `names` (every track unless given) at their moment `index` take `easing`,
    /// clearing any custom cubic Bézier handles so standard easing presets reset cleanly.
    mutating func setEasing(_ easing: Easing, ofMomentAt index: Int, in names: [Track.Name] = Track.Name.allCases) {
        changeKeys(at: moments(in: names)[index].time, in: names) { track, k in
            track.keys[k].easing = easing
            track.keys[k].inHandle = nil
            track.keys[k].outHandle = nil
            if easing == .hold, k + 1 < track.keys.count {
                track.keys[k + 1].inHandle = nil
            }
        }
    }

    /// The keys of `names` (every track unless given) at their moment `index` add `turns` whole
    /// turns on the way to their next key; only tracks that turn (`Track.Name.canTurn`) and keys
    /// with a next key take them.
    mutating func setTurns(_ turns: Int, ofMomentAt index: Int, in names: [Track.Name] = Track.Name.allCases) {
        changeKeys(at: moments(in: names)[index].time, in: names) { track, k in
            if track.name.canTurn, k + 1 < track.keys.count { track.keys[k].turns = turns.clamped(to: Track.Key.turnsRange) }
        }
    }

    /// Changes the key each of `names` has at `time`, where it has one: what a moment's edits
    /// act on.
    private mutating func changeKeys(at time: Double, in names: [Track.Name], _ change: (inout Track, Int) -> Void) {
        for t in tracks.indices where names.contains(tracks[t].name) {
            if let k = tracks[t].keyIndex(at: time) { change(&tracks[t], k) }
        }
    }

    /// Whether a key of `names` at their moment `index` can turn: in a track that turns, with a
    /// key after it.
    func canTurn(momentAt index: Int, in names: [Track.Name] = Track.Name.allCases) -> Bool {
        canTurn(momentAtTime: moments(in: names, comparingKeys: false)[index].time, in: names)
    }

    /// The same, for the moment at `time`: what a caller that already has the moments' times
    /// asks (the strip, for every key's menu), so the list isn't merged again for each.
    func canTurn(momentAtTime time: Double, in names: [Track.Name]) -> Bool {
        names.contains { name in
            let track = track(name)
            guard name.canTurn, let k = track.keyIndex(at: time) else { return false }
            return k + 1 < track.keys.count
        }
    }

    /// The turns of the keys of `names` at their moment `index`: the first turning track's key
    /// there, 0 if none.
    func turns(ofMomentAt index: Int, in names: [Track.Name] = Track.Name.allCases) -> Int {
        turns(ofMomentAtTime: moments(in: names, comparingKeys: false)[index].time, in: names)
    }

    /// The same, for the moment at `time` (see `canTurn(momentAtTime:in:)`).
    func turns(ofMomentAtTime time: Double, in names: [Track.Name]) -> Int {
        for name in names where name.canTurn {
            if let k = track(name).keyIndex(at: time) { return track(name).keys[k].turns }
        }
        return 0
    }

    /// Each Camera key that is also in `other` (same id) takes its camera from there. Undo uses
    /// this: cameras are never undone (`AppState`), except that a key that comes back brings its own.
    mutating func keepCameras(from other: Timeline) {
        let c = Self.place(of: .camera)
        // Their keys' places by id, made once: looked for key by key, a clip of 973 Camera
        // keys spent 24 ms here at every edit of a key.
        let theirs = other.tracks[c].keys
        let places = Dictionary(theirs.indices.map { (theirs[$0].id, $0) }, uniquingKeysWith: { first, _ in first })
        for k in tracks[c].keys.indices {
            if let place = places[tracks[c].keys[k].id] {
                tracks[c].keys[k].scene.camera = theirs[place].scene.camera
            }
        }
    }

    /// Replaces the camera stored in the Camera key with `id`, returning its previous camera if found.
    mutating func setCamera(_ camera: OrbitCamera, ofKeyID id: UUID) -> OrbitCamera? {
        let c = Self.place(of: .camera)
        guard let index = tracks[c].keys.firstIndex(where: { $0.id == id }) else { return nil }
        let previous = tracks[c].keys[index].scene.camera
        tracks[c].keys[index].scene.camera = camera
        return previous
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
/// no keys isn't written, nor a key's turns when it has none. Example:
///
///     "timeline": { "length": 10, "cameraPath": "smooth",
///       "tracks": { "camera": [ { "id": "…", "time": 0, "easing": "ease", "turns": 1,
///                                 "settings": { "camera": { … } } }, … ],
///                   "lights": [ { …, "settings": { "sunAzimuth": 40, "lights": [ … ], … } } ] } }
nonisolated extension Timeline: Codable {
    private enum CodingKeys: String, CodingKey {
        case length, cameraPath, tracks
    }

    private enum KeyCodingKeys: String, CodingKey {
        case id, time, easing, turns, inHandle, outHandle, settings
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(length, forKey: .length)
        try c.encode(cameraPath, forKey: .cameraPath)
        var tracksContainer = c.nestedContainer(keyedBy: TrackSetting.FileKey.self, forKey: .tracks)
        for track in tracks where !track.keys.isEmpty {
            var keysContainer = tracksContainer.nestedUnkeyedContainer(forKey: TrackSetting.FileKey(track.name.rawValue))
            for (index, key) in track.keys.enumerated() {
                var k = keysContainer.nestedContainer(keyedBy: KeyCodingKeys.self)
                try k.encode(key.id, forKey: .id)
                try k.encode(key.time, forKey: .time)
                try k.encode(key.easing, forKey: .easing)
                // Only when it turns, so files without turns stay as they were.
                if key.turns != 0 { try k.encode(key.turns, forKey: .turns) }
                // Only when custom handles are set, so existing files stay unchanged.
                if let inHandle = key.inHandle, track.canArrive(at: index) {
                    try k.encode(inHandle, forKey: .inHandle)
                }
                if let outHandle = key.outHandle, track.canLeave(at: index) {
                    try k.encode(outHandle, forKey: .outHandle)
                }
                var settings = k.nestedContainer(keyedBy: TrackSetting.FileKey.self, forKey: .settings)
                for setting in track.name.settings { try setting.encode(key.scene, &settings) }
            }
        }
    }

    init(from decoder: Decoder) throws {
        self = try Reading(from: decoder).timeline
    }

    /// A timeline as read from a file, and how many of its keys were damaged and left out.
    /// `SceneFile` reads this rather than `Timeline` itself, so it can say what was lost.
    ///
    /// A field missing from a saved file keeps its default; an unknown track, easing or camera
    /// path (from a newer version) is skipped or falls back without a word. A key that is there
    /// but won't decode (a setting of the wrong type, say) is damaged: it is skipped and counted,
    /// and the other keys load. A timeline whose own shape is wrong (`tracks` not an object)
    /// throws, and `SceneFile` drops it whole.
    struct Reading: Decodable {
        var timeline: Timeline
        var damagedKeys = 0

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            timeline = Timeline(length: 10,
                                cameraPath: (try? c.decodeIfPresent(CameraPath.self, forKey: .cameraPath)) ?? .smooth)
            if c.contains(.tracks) {
                let tracksContainer = try c.nestedContainer(keyedBy: TrackSetting.FileKey.self, forKey: .tracks)
                for t in timeline.tracks.indices {
                    let name = timeline.tracks[t].name
                    guard tracksContainer.contains(TrackSetting.FileKey(name.rawValue)) else { continue }
                    var keysContainer = try tracksContainer.nestedUnkeyedContainer(forKey: TrackSetting.FileKey(name.rawValue))
                    while !keysContainer.isAtEnd {
                        // `superDecoder()` moves on to the next key even when this one fails.
                        let keyDecoder = try keysContainer.superDecoder()
                        do {
                            timeline.tracks[t].keys.append(try Self.key(of: name, from: keyDecoder))
                        } catch {
                            damagedKeys += 1
                        }
                    }
                    timeline.tracks[t].keys.sort { $0.time < $1.time }
                }
            }
            // After the keys: `length`'s `didSet` keeps it long enough for the last one.
            timeline.length = try c.decodeIfPresent(Double.self, forKey: .length) ?? 10
        }

        private static func key(of name: Track.Name, from decoder: Decoder) throws -> Track.Key {
            let k = try decoder.container(keyedBy: KeyCodingKeys.self)
            var key = Track.Key(id: try k.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
                                time: try k.decodeIfPresent(Double.self, forKey: .time) ?? 0,
                                // An unknown easing (from a newer version) falls back to steady.
                                easing: (try? k.decodeIfPresent(Easing.self, forKey: .easing)) ?? .steady,
                                scene: SceneModel(),
                                turns: (try? k.decodeIfPresent(Int.self, forKey: .turns)) ?? 0,
                                inHandle: try? k.decodeIfPresent(CurveHandle.self, forKey: .inHandle),
                                outHandle: try? k.decodeIfPresent(CurveHandle.self, forKey: .outHandle))
            if k.contains(.settings) {
                let settings = try k.nestedContainer(keyedBy: TrackSetting.FileKey.self, forKey: .settings)
                for setting in name.settings { try setting.decode(settings, &key.scene) }
            }
            return key
        }
    }

    /// Every key's settings made safe to draw; in each track times inside the allowed range and
    /// in order, at least `minimumGap` apart (two keys at one time would divide by zero on the
    /// smooth camera path); the length long enough for the last key. Keys pushed past the end are
    /// dropped: only a hand-edited file has keys crammed there (`SceneFile` counts them, so the
    /// window can say so). Every key's id is its own (`giveCopiedKeysNewIDs`).
    func clamped() -> Timeline {
        var timeline = self
        for t in tracks.indices {
            var keys = tracks[t].keys.map {
                var key = $0
                key.time = $0.time.isFinite ? $0.time.clamped(to: 0...Self.lengthRange.upperBound) : 0
                key.scene = $0.scene.clamped()
                key.turns = tracks[t].name.canTurn ? $0.turns.clamped(to: Track.Key.turnsRange) : 0
                key.inHandle = $0.inHandle?.clamped()
                key.outHandle = $0.easing == .hold ? nil : $0.outHandle?.clamped()
                return key
            }.sorted { $0.time < $1.time }
            for i in keys.indices.dropFirst() {
                keys[i].time = max(keys[i].time, keys[i - 1].time + Self.minimumGap)
            }
            keys.removeAll { $0.time > Self.lengthRange.upperBound }
            if !keys.isEmpty {
                keys[0].inHandle = nil
                for i in keys.indices.dropFirst() where keys[i - 1].easing == .hold {
                    keys[i].inHandle = nil
                }
                keys[keys.count - 1].turns = 0  // nothing after it to turn towards
                keys[keys.count - 1].outHandle = nil
            }
            timeline.tracks[t].keys = keys
        }
        // Looks like a no-op, but assigning `length` runs its `didSet`, which keeps it inside
        // `lengthRange` and long enough for the last key. The keys have just changed, so it has
        // to run again here.
        timeline.length = length
        timeline.giveCopiedKeysNewIDs()
        return timeline
    }

    /// A key whose id an earlier key already has (a key copied by hand in a file) gets a new one:
    /// edits and undo find a key by its id, so two sharing one would both act on the first. Across
    /// all tracks, as a mark is looked up among all of them (`index(of:in:)`). The new id is worked
    /// out from the old one, not random, so a file loaded twice gives equal timelines
    /// (`VideoFolder.asSaved`).
    private mutating func giveCopiedKeysNewIDs() {
        var used = Set(tracks.flatMap { $0.keys.map(\.id) })
        guard used.count < keyCount else { return }
        var seen = Set<UUID>()
        // Counts on across the whole timeline: starting again at each key would take minutes on a
        // file made of thousands of copies.
        var copy: UInt32 = 0
        for t in tracks.indices {
            for k in tracks[t].keys.indices {
                let original = tracks[t].keys[k].id
                guard !seen.insert(original).inserted else { continue }
                var id = original
                repeat {
                    copy += 1
                    id = UUID(copy: copy, of: original)
                } while !used.insert(id).inserted
                tracks[t].keys[k].id = id
            }
        }
    }
}
