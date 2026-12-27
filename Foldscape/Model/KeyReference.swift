import Foundation

/// How a key is named from outside the window (the control channel), with no click to select it:
/// a row and a time (`shape@3`, `lane:light@3`, `all@3`), or the start of a key's id
/// (`id:7f3a9c1e`), which is saved in the file and so stays the same when the key is retimed.
/// A row is one track, a lane (`lane:` first, since Shape and Surface name both a lane and a
/// track) or every track, as on the strip; naming it needs no lane to be open or shown.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated enum KeyReference: Equatable {
    case at(KeyRow, time: Double)
    case id(prefix: String)

    /// The keys a reference stands for: one per track of its row that has a key at that moment.
    struct Found: Equatable {
        var row: KeyRow
        /// The moment's time (its first key's; the others are within half a gap).
        var time: Double
        var keys: [Place]

        var tracks: [Track.Name] { keys.map(\.track) }
    }

    /// One key: its track and its place among that track's keys.
    struct Place: Equatable {
        var track: Track.Name
        var index: Int
    }

    struct NotFound: Error, Equatable, CustomStringConvertible {
        let description: String
    }

    /// The fewest characters of an id a reference may give: fewer would match by chance.
    static let shortestIDPrefix = 4

    init?(_ text: String) {
        if text.hasPrefix("id:") {
            let prefix = text.dropFirst(3).lowercased()
            guard prefix.count >= Self.shortestIDPrefix, prefix.allSatisfy({ $0.isHexDigit || $0 == "-" }) else { return nil }
            self = .id(prefix: prefix)
            return
        }
        guard let at = text.lastIndex(of: "@"),
              let row = KeyRow(referenceName: String(text[..<at])),
              let time = Double(text[text.index(after: at)...]), time.isFinite, time >= 0 else { return nil }
        self = .at(row, time: time)
    }

    /// The keys it names in `timeline`, or why it names none.
    func find(in timeline: Timeline) throws -> Found {
        switch self {
        case .at(let row, let time):
            guard let moment = timeline.moment(at: time, in: row.tracks) else {
                let times = timeline.moments(in: row.tracks).map { Self.seconds($0.time) }
                let have = times.isEmpty ? "it has no keys" : "its keys are at \(times.joined(separator: ", "))"
                throw NotFound(description: "no \(row.referenceName) key at \(Self.seconds(time)) s (\(have))")
            }
            let keys = row.tracks.compactMap { name in
                timeline.track(name).keyIndex(at: moment.time).map { Place(track: name, index: $0) }
            }
            return Found(row: row, time: moment.time, keys: keys)
        case .id(let prefix):
            var matches: [(Place, Track.Key)] = []
            for name in Track.Name.allCases {
                for (index, key) in timeline.track(name).keys.enumerated()
                where key.id.uuidString.lowercased().hasPrefix(prefix) {
                    matches.append((Place(track: name, index: index), key))
                }
            }
            guard let first = matches.first else {
                throw NotFound(description: "no key's id starts with '\(prefix)' (list them with 'keys')")
            }
            guard matches.count == 1 else {
                let names = matches.map { "\($0.0.track.rawValue)@\(Self.seconds($0.1.time))" }
                throw NotFound(description: "'\(prefix)' starts the ids of \(matches.count) keys (\(names.joined(separator: ", "))): give more of it")
            }
            return Found(row: .track(first.0.track), time: first.1.time, keys: [first.0])
        }
    }

    /// A time as short as it can be written and still read back exactly.
    static func seconds(_ time: Double) -> String {
        time == time.rounded() && abs(time) < 1e15 ? String(Int(time)) : String(time)
    }
}

nonisolated extension KeyRow {
    /// A row's name in a `KeyReference`: `all`, `lane:light`, or a track's name (`sky`).
    var referenceName: String {
        switch self {
        case .allKeys: "all"
        case .lane(let lane): "lane:" + lane.rawValue
        case .track(let name): name.rawValue
        }
    }

    init?(referenceName: String) {
        if referenceName == "all" {
            self = .allKeys
        } else if referenceName.hasPrefix("lane:"), let lane = Lane(rawValue: String(referenceName.dropFirst(5))) {
            self = .lane(lane)
        } else if let name = Track.Name(rawValue: referenceName) {
            self = .track(name)
        } else {
            return nil
        }
    }

    /// Every name a row can be given, for a usage line.
    static let referenceNames = "all | lane:" + Lane.allCases.map(\.rawValue).joined(separator: "|")
        + " | " + Track.Name.allCases.map(\.rawValue).joined(separator: "|")
}
