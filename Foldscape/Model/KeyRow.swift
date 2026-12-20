import Foundation

/// A row of keys on the strip: All keys (every track), a lane (its tracks' keys
/// merged), or one track of an opened lane. A key edit made on a row acts on its tracks only.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated enum KeyRow: Hashable {
    case allKeys
    case lane(Lane)
    case track(Track.Name)

    var tracks: [Track.Name] {
        switch self {
        case .allKeys: Track.Name.allCases
        case .lane(let lane): lane.tracks
        case .track(let name): [name]
        }
    }

    /// Whether its keys can take whole turns: not All keys, which stands for both the Camera and
    /// Placement tracks and so has no turns of its own.
    var takesTurns: Bool { self != .allKeys }

    /// The row among `rows` that stands for `track`: the track's own row if its
    /// lane is open, else its lane, else All keys (the lanes folded away).
    static func showing(_ track: Track.Name, in rows: [KeyRow]) -> KeyRow {
        [.track(track), .lane(Lane.showing(track))].first { rows.contains($0) } ?? .allKeys
    }

    /// The rows from the top: All keys, then, unless the lanes are folded away, each lane
    /// followed by its tracks when it is open.
    static func shown(lanes: Bool, open: Set<Lane>) -> [KeyRow] {
        guard lanes else { return [.allKeys] }
        return [.allKeys] + Lane.allCases.flatMap { lane in
            [.lane(lane)] + (lane.opens && open.contains(lane) ? lane.tracks.map { .track($0) } : [])
        }
    }

    /// The rows from the top, hiding lanes whose tracks have no keys when `showEmptyLanes` is
    /// false. An explicitly opened lane still shows both of its tracks underneath so their `+`
    /// buttons stay reachable.
    static func shown(lanes: Bool, open: Set<Lane>, timeline: Timeline, showEmptyLanes: Bool) -> [KeyRow] {
        guard lanes else { return [.allKeys] }
        if showEmptyLanes { return shown(lanes: true, open: open) }
        return [.allKeys] + Lane.allCases.flatMap { lane -> [KeyRow] in
            let hasKeys = lane.tracks.contains { !timeline.track($0).keys.isEmpty }
            guard hasKeys else { return [] }
            return [.lane(lane)] + (lane.opens && open.contains(lane) ? lane.tracks.map { .track($0) } : [])
        }
    }
}
