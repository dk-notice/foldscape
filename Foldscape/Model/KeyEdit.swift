import Foundation

/// An edit to the timeline's keys named from outside the window (the control channel's
/// `key add|set|move|copy|delete|clear|ease|turns|handle`, step 65f): which key by track and
/// time or by id (`KeyReference`), never by the cursor or the selection. Each edit gives the
/// whole document after it, or is refused with nothing changed: there is no half-done edit.
///
/// The edits are the strip's own (`Timeline.addKey`, `retimeMoment`, `setEasing`, …), so a key
/// made here is no different from one made by a click. What is added is exactness: the time is
/// given, a partial edit names the values it changes (`ScenePatch`), and whatever the timeline
/// adjusted on the way (a time kept clear of a neighbour, turns shared with a new key, handles
/// an easing cleared) is listed in `Outcome.notes` instead of happening unseen.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated enum KeyEdit: Equatable, Sendable {
    /// Which of a key's two timing handles: `in` shapes the arrival from the key before, `out`
    /// the departure towards the next.
    enum HandleSide: String, Sendable {
        case `in`, out
    }

    /// A key in each of the row's tracks that has none at `time`, holding what the clip shows
    /// there (so the picture doesn't jump), with `patch` laid over it.
    case add(KeyRow, time: Double, patch: String?)
    /// The values `patch` names, in the keys it names; every other value stays.
    case set(KeyReference, patch: String)
    case move(KeyReference, to: Double)
    case copy(KeyReference, to: Double)
    case delete(KeyReference)
    /// Every key of the row's tracks.
    case clear(KeyRow)
    case ease(KeyReference, Timeline.Easing)
    case turns(KeyReference, Int)
    case handle(KeyReference, HandleSide, CurveHandle)
    case resetHandles(KeyReference)

    /// The word after `key` that asks for this edit.
    var verb: String {
        switch self {
        case .add: "add"
        case .set: "set"
        case .move: "move"
        case .copy: "copy"
        case .delete: "delete"
        case .clear: "clear"
        case .ease: "ease"
        case .turns: "turns"
        case .handle, .resetHandles: "handle"
        }
    }

    struct Refused: Error, Equatable, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    /// One key by its track and id: where it is in time may be what the edit changed.
    struct Stored: Equatable {
        var track: Track.Name
        var id: UUID
    }

    struct Outcome {
        /// The document after the edit.
        var document: SceneDocument
        var row: KeyRow
        /// The keys the edit made or changed, to read back as stored.
        var keys: [Stored] = []
        /// The paths a patch named, by the track holding them: the values to read back.
        var patchedPaths: [Track.Name: [String]] = [:]
        /// The keys the edit removed, as `TimelineReadback.summary` gave them before.
        var removed: [[String: Any]] = []
        /// What was adjusted on the way, in plain words.
        var notes: [String] = []
    }

    /// The document after this edit. `cursor` matters only to `clear`, which leaves the cleared
    /// tracks' settings as they are there (`SceneDocument.clearTracks`).
    func applied(to document: SceneDocument, cursor: Double) throws -> Outcome {
        let timeline = document.timeline
        var outcome: Outcome
        switch self {
        case .add(let row, let asked, let patch):
            try Self.checkInside(asked, timeline)
            let time = Self.landing(asked, in: row.tracks, of: timeline)
            let missing = row.tracks.filter { timeline.track($0).keyIndex(at: time) == nil }
            guard !missing.isEmpty else {
                throw Refused("\(row.referenceName) already has a key at \(Self.seconds(time)) s: change it with 'key set'")
            }
            // What the clip shows there: each track's own key or blend, the live scene for a
            // track without keys.
            var scene = document.scene(at: time)
            outcome = Outcome(document: document, row: row)
            if let patch {
                (scene, outcome.patchedPaths) = try Self.laying(patch, over: scene, for: missing)
            }
            outcome.document.addKey(scene, at: time, in: missing)
            outcome.keys = Self.stored(at: time, in: missing, of: outcome.document.timeline)
            outcome.notes += Self.timeNotes(asked: asked, stored: time, before: timeline)

        case .set(let reference, let patch):
            let found = try Self.find(reference, in: timeline)
            let tracks = found.tracks
            // The keys' settings side by side in one scene, so one patch can name values of
            // several tracks (`all@3`); a track with no key there is refused before it is read.
            var scene = SceneModel()
            for place in found.keys {
                place.track.copy(from: timeline.track(place.track).keys[place.index].scene, into: &scene)
            }
            outcome = Outcome(document: document, row: found.row)
            (scene, outcome.patchedPaths) = try Self.laying(patch, over: scene, for: tracks)
            for place in found.keys {
                let edited = place.track.isolated(scene)
                outcome.document.timeline.updateTrack(place.track) { $0.keys[place.index].scene = edited }
            }
            outcome.keys = Self.stored(at: found.time, in: tracks, of: timeline)

        case .move(let reference, let asked):
            let found = try Self.find(reference, in: timeline)
            try Self.checkInside(asked, timeline)
            // Only the tracks keyed there: their own neighbours are the ones a key can't pass.
            let tracks = found.tracks
            let moments = timeline.moments(in: tracks)
            let index = try Self.momentIndex(of: found, in: timeline)
            let name = "\(found.row.referenceName)@\(Self.seconds(found.time))"
            for neighbour in [index - 1, index + 1] where moments.indices.contains(neighbour) {
                let other = moments[neighbour].time
                if Timeline.isSameMoment(asked, other) {
                    throw Refused("can't move \(name) to \(Self.seconds(asked)) s: its track already has a key at \(Self.seconds(other)) s")
                }
                if (neighbour < index) == (asked < other) {
                    throw Refused("can't move \(name) to \(Self.seconds(asked)) s: it would pass its track's key at "
                                  + "\(Self.seconds(other)) s (a key keeps its place among its track's keys: 'key copy' it there, then 'key delete' this one)")
                }
            }
            outcome = Outcome(document: document, row: found.row)
            let ids = found.keys.map { Stored(track: $0.track, id: timeline.track($0.track).keys[$0.index].id) }
            let time = outcome.document.timeline.retimeMoment(at: index, in: tracks, to: asked)
            outcome.keys = ids
            outcome.notes += Self.timeNotes(asked: asked, stored: time, before: timeline, moving: tracks)

        case .copy(let reference, let asked):
            let found = try Self.find(reference, in: timeline)
            try Self.checkInside(asked, timeline)
            let tracks = found.tracks
            let time = Self.landing(asked, in: tracks, of: timeline)
            guard !Timeline.isSameMoment(time, found.time) else {
                throw Refused("can't copy \(found.row.referenceName)@\(Self.seconds(found.time)) to "
                              + "\(Self.seconds(asked)) s: that is where the key is")
            }
            outcome = Outcome(document: document, row: found.row)
            for place in found.keys {
                let source = timeline.track(place.track).keys[place.index]
                if timeline.track(place.track).keyIndex(at: time) != nil {
                    outcome.notes.append("replaced the settings of the \(place.track.rawValue) key already at "
                                         + "\(Self.seconds(time)) s (it keeps its id, easing, turns and handles)")
                }
                // As Duplicate Key: the source's settings and easing, not its turns or handles,
                // which belong to the stretch it starts.
                outcome.document.timeline.addKey(source.scene, at: time, in: [place.track], easing: source.easing)
            }
            outcome.keys = Self.stored(at: time, in: tracks, of: outcome.document.timeline)
            outcome.notes += Self.timeNotes(asked: asked, stored: time, before: timeline)

        case .delete(let reference):
            let found = try Self.find(reference, in: timeline)
            let tracks = found.tracks
            let index = try Self.momentIndex(of: found, in: timeline)
            outcome = Outcome(document: document, row: found.row)
            outcome.removed = found.keys.map { TimelineReadback.summary(ofKeyAt: $0.index, in: timeline.track($0.track)) }
            outcome.document.deleteKey(at: index, in: tracks)
            outcome.notes += Self.emptiedNotes(tracks, in: outcome.document.timeline, where: "there")

        case .clear(let row):
            let tracks = row.tracks.filter { !timeline.track($0).keys.isEmpty }
            guard !tracks.isEmpty else { throw Refused("\(row.referenceName) has no keys to clear") }
            outcome = Outcome(document: document, row: row)
            outcome.removed = tracks.flatMap { name in
                timeline.track(name).keys.indices.map { TimelineReadback.summary(ofKeyAt: $0, in: timeline.track(name)) }
            }
            outcome.document.clearTracks(tracks, at: cursor)
            outcome.notes += Self.emptiedNotes(tracks, in: outcome.document.timeline,
                                               where: "at the cursor (\(Self.seconds(cursor)) s)")

        case .ease(let reference, let easing):
            let found = try Self.find(reference, in: timeline)
            let tracks = found.tracks
            let index = try Self.momentIndex(of: found, in: timeline)
            outcome = Outcome(document: document, row: found.row)
            outcome.document.timeline.setEasing(easing, ofMomentAt: index, in: tracks)
            outcome.keys = Self.stored(at: found.time, in: tracks, of: timeline)

        case .turns(let reference, let turns):
            let range = Track.Key.turnsRange
            guard range.contains(turns) else {
                throw Refused("turns are whole numbers from \(range.lowerBound) to \(range.upperBound)")
            }
            let found = try Self.find(reference, in: timeline)
            guard found.row.takesTurns else {
                throw Refused("'all' has no turns of its own: name the Camera or Placement key (camera@\(Self.seconds(found.time)))")
            }
            let turning = found.keys.filter(\.track.canTurn)
            guard !turning.isEmpty else {
                throw Refused("only Camera and Placement keys take turns")
            }
            let tracks = turning.map(\.track)
            guard let index = timeline.momentIndex(at: found.time, in: tracks),
                  timeline.canTurn(momentAt: index, in: tracks) else {
                throw Refused("that is its track's last key: there is no next key to turn towards")
            }
            outcome = Outcome(document: document, row: found.row)
            outcome.document.timeline.setTurns(turns, ofMomentAt: index, in: tracks)
            outcome.keys = Self.stored(at: found.time, in: tracks, of: timeline)

        case .handle(let reference, let side, let handle):
            guard CurveHandle.range.contains(handle.dx), CurveHandle.range.contains(handle.dy) else {
                throw Refused("a handle's dx and dy are each from 0 to 1")
            }
            let found = try Self.find(reference, in: timeline)
            outcome = Outcome(document: document, row: found.row)
            for place in found.keys {
                let track = timeline.track(place.track)
                let name = "the \(place.track.rawValue) key at \(Self.seconds(track.keys[place.index].time)) s"
                switch side {
                case .in:
                    guard place.index > 0 else {
                        throw Refused("\(name) is its track's first: nothing arrives at it")
                    }
                    guard track.canArrive(at: place.index) else {
                        throw Refused("the key before \(name) holds, then jumps: there is no arrival to shape")
                    }
                case .out:
                    guard place.index + 1 < track.keys.count else {
                        throw Refused("\(name) is its track's last: nothing leaves it")
                    }
                    guard track.canLeave(at: place.index) else {
                        throw Refused("\(name) holds, then jumps: there is no departure to shape")
                    }
                }
                let id = track.keys[place.index].id
                outcome.document.timeline.setHandles(ofKeyID: id, in: place.track,
                                                     inHandle: side == .in ? .some(handle) : nil,
                                                     outHandle: side == .out ? .some(handle) : nil)
            }
            outcome.keys = Self.stored(at: found.time, in: found.tracks, of: timeline)

        case .resetHandles(let reference):
            let found = try Self.find(reference, in: timeline)
            outcome = Outcome(document: document, row: found.row)
            for place in found.keys {
                let id = timeline.track(place.track).keys[place.index].id
                outcome.document.timeline.setHandles(ofKeyID: id, in: place.track, inHandle: .some(nil), outHandle: .some(nil))
            }
            outcome.keys = Self.stored(at: found.time, in: found.tracks, of: timeline)
        }
        outcome.notes += sideEffects(from: timeline, to: outcome.document.timeline)
        return outcome
    }

    // MARK: Finding and placing

    private static func seconds(_ time: Double) -> String { KeyReference.seconds(time) }

    private static func find(_ reference: KeyReference, in timeline: Timeline) throws -> KeyReference.Found {
        do {
            return try reference.find(in: timeline)
        } catch let error as KeyReference.NotFound {
            throw Refused(error.description)
        }
    }

    /// Where the found keys' moment is among the moments of their own tracks.
    private static func momentIndex(of found: KeyReference.Found, in timeline: Timeline) throws -> Int {
        guard let index = timeline.momentIndex(at: found.time, in: found.tracks) else {
            throw Refused("no key at \(seconds(found.time)) s")
        }
        return index
    }

    /// A key is never put past the clip's end by being pulled back to it: the time given is
    /// the time meant.
    private static func checkInside(_ time: Double, _ timeline: Timeline) throws {
        guard time <= timeline.length else {
            throw Refused("\(seconds(time)) s is past the clip's end (length \(seconds(timeline.length)) s)")
        }
    }

    /// Where a key asked for at `time` in `tracks` lands: on the moment already there, or a gap
    /// clear of a neighbouring one (`Timeline.addKey`'s rule, asked of a copy).
    private static func landing(_ time: Double, in tracks: [Track.Name], of timeline: Timeline) -> Double {
        var scratch = timeline
        return scratch.addKey(SceneModel(), at: time, in: tracks)
    }

    private static func stored(at time: Double, in tracks: [Track.Name], of timeline: Timeline) -> [Stored] {
        tracks.compactMap { name in
            let track = timeline.track(name)
            return track.keyIndex(at: time).map { Stored(track: name, id: track.keys[$0].id) }
        }
    }

    // MARK: A patch on keys

    /// `scene` with the patch laid over it, and the paths the patch names by track. Every value
    /// named must belong to one of `tracks`, the ones the edit keys: a value of another track
    /// would be dropped unseen.
    private static func laying(_ json: String, over scene: SceneModel,
                               for tracks: [Track.Name]) throws -> (SceneModel, [Track.Name: [String]]) {
        do {
            let patch = try ScenePatch.object(from: Data(json.utf8))
            var paths: [Track.Name: [String]] = [:]
            for (name, value) in patch.sorted(by: { $0.key < $1.key }) {
                // The lighting is two tracks' (Lights and Sky): its values are told apart one
                // level down.
                let parts: [(path: String, setting: String, value: Any)]
                if name == "lighting" {
                    // Not an object: `ScenePatch` says what is wrong with it.
                    parts = (value as? [String: Any] ?? [:]).sorted { $0.key < $1.key }
                        .map { ("lighting.\($0.key)", $0.key, $0.value) }
                } else {
                    parts = [(name, name, value)]
                }
                for part in parts {
                    guard let track = TrackSetting.all.first(where: { $0.name == part.setting })?.track else {
                        throw Refused("unknown key '\(part.path)'")
                    }
                    guard tracks.contains(track) else {
                        throw Refused("'\(part.path)' is a \(track.rawValue) value, and this edit is to "
                                      + tracks.map(\.rawValue).joined(separator: ", ")
                                      + " (name a \(track.rawValue) key, or add one with 'key add')")
                    }
                    paths[track, default: []] += leaves(of: part.value, at: part.path)
                }
            }
            return (try ScenePatch.apply(patch, to: scene), paths)
        } catch let error as ScenePatch.PatchError {
            throw Refused(error.description)
        }
    }

    /// The paths of the values a patch gives: an object's members one by one, anything else
    /// (a number, a list, replaced whole) as itself.
    private static func leaves(of value: Any, at path: String) -> [String] {
        guard let object = value as? [String: Any], !object.isEmpty else { return [path] }
        return object.keys.sorted().flatMap { leaves(of: object[$0]!, at: "\(path).\($0)") }
    }

    // MARK: What was adjusted

    /// Why a key isn't at the time asked: it joined a moment already there (a new key within
    /// half a gap of one, a moved key within a gap of another track's, or either with no room
    /// to stand apart), or was kept a gap from one. `moving`: the tracks of a key that was
    /// moved, whose own keys it can't join (`Timeline.retimeMoment` has the same rule).
    private static func timeNotes(asked: Double, stored: Double, before: Timeline, moving: [Track.Name] = []) -> [String] {
        guard stored != asked else { return [] }
        let others = before.moments(in: Track.Name.allCases.filter { !moving.contains($0) }, comparingKeys: false).map(\.time)
        if others.contains(stored) {
            return ["asked \(seconds(asked)) s: joined the keys already at \(seconds(stored)) s (two moments are never closer than \(seconds(Timeline.minimumGap)) s)"]
        }
        return ["asked \(seconds(asked)) s: stored at \(seconds(stored)) s, to stay \(seconds(Timeline.minimumGap)) s from the key beside it"]
    }

    /// A track left without keys no longer plays: what it showed becomes the live scene's.
    private static func emptiedNotes(_ tracks: [Track.Name], in timeline: Timeline, where place: String) -> [String] {
        tracks.filter { timeline.track($0).keys.isEmpty }.map {
            "\($0.rawValue) has no keys left: its settings as they were \(place) are now the live scene's"
        }
    }

    /// What the edit changed in keys beside the one it names, or beyond what it asked: turns
    /// shared with a key added inside a spin or passed on by a deleted one, and custom handles
    /// an easing or a neighbour's change cleared.
    private func sideEffects(from before: Timeline, to after: Timeline) -> [String] {
        var asksForTurns = false, asksForHandles = false
        switch self {
        case .turns: asksForTurns = true
        case .handle, .resetHandles: asksForHandles = true
        default: break
        }
        var notes: [String] = []
        for name in Track.Name.allCases {
            let old = before.track(name), new = after.track(name)
            guard old != new else { continue }
            for (k, key) in new.keys.enumerated() {
                let label = "the \(name.rawValue) key at \(Self.seconds(key.time)) s"
                guard let was = old.keys.firstIndex(where: { $0.id == key.id }) else {
                    if key.turns != 0 { notes.append("\(label) is new inside a spin and takes \(key.turns) of its turns") }
                    continue
                }
                if !asksForTurns, old.keys[was].turns != key.turns {
                    notes.append("\(label) now has \(key.turns) turns (it had \(old.keys[was].turns))")
                }
                if !asksForHandles {
                    if old.canArrive(at: was), old.keys[was].inHandle != nil, !(new.canArrive(at: k) && key.inHandle != nil) {
                        notes.append("\(label) lost its custom in-handle")
                    }
                    if old.canLeave(at: was), old.keys[was].outHandle != nil, !(new.canLeave(at: k) && key.outHandle != nil) {
                        notes.append("\(label) lost its custom out-handle")
                    }
                }
            }
        }
        return notes
    }
}
