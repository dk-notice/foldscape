import Foundation

/// The timeline and the scene written out as JSON for a reader outside the window (the control
/// channel): the keys with their ids, times, easing, turns and handles, a key's settings, and
/// the scene at a time. Values are named as a scene file's `scene` names them
/// (`material.roughness`, `lighting.fog`), the names `patch` takes, whichever track holds them:
/// a saved Lights or Sky key writes its settings without `lighting`, and a reader shouldn't
/// need to know that.
///
/// Everything here reads; nothing changes the timeline.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated enum TimelineReadback {
    struct ReadError: Error, Equatable, CustomStringConvertible {
        let description: String
    }

    /// One key without its settings: what `keys` lists.
    static func summary(ofKeyAt index: Int, in track: Track) -> [String: Any] {
        let key = track.keys[index]
        func handle(_ handle: CurveHandle?) -> Any {
            handle.map { ["dx": $0.dx, "dy": $0.dy] as [String: Any] } ?? NSNull()
        }
        return [
            "track": track.name.rawValue,
            "id": key.id.uuidString.lowercased(),
            "time": key.time,
            "easing": key.easing.rawValue,
            "turns": key.turns,
            // As saved: a handle the track can't use there (into its first key, out of its
            // last or of a Hold key) isn't one.
            "inHandle": handle(track.canArrive(at: index) ? key.inHandle : nil),
            "outHandle": handle(track.canLeave(at: index) ? key.outHandle : nil),
            // False for a key drawn hollow: nothing moves on the way to it.
            "changes": index == 0 || track.moves(into: index),
        ]
    }

    /// A whole scene, as a scene file's `scene` holds it.
    static func scene(_ scene: SceneModel) throws -> [String: Any] {
        let data = try JSONEncoder().encode(scene)
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    /// The settings a key of `track` holds, out of its scene: the rest of a key's scene is
    /// never played.
    static func settings(of key: Track.Key, in track: Track.Name) throws -> [String: Any] {
        let whole = try scene(key.scene)
        let lighting = whole["lighting"] as? [String: Any] ?? [:]
        var own: [String: Any] = [:], ownLighting: [String: Any] = [:]
        for setting in track.settings {
            if let value = whole[setting.name] {
                own[setting.name] = value
            } else if let value = lighting[setting.name] {
                ownLighting[setting.name] = value
            }
        }
        if !ownLighting.isEmpty { own["lighting"] = ownLighting }
        return own
    }

    /// The values at `paths` in a scene or a key's settings written out, by path. A path is
    /// names joined by dots, a list's item by its place from 0: `fractal.scale`,
    /// `lighting.lights[0].brightness`. A path may name a whole part (`camera`).
    static func values(at paths: [String], in object: [String: Any]) throws -> [String: Any] {
        var values: [String: Any] = [:]
        for path in paths { values[path] = try value(at: path, in: object) }
        return values
    }

    private static func value(at path: String, in object: [String: Any]) throws -> Any {
        var current: Any = object
        var walked = ""
        for part in path.split(separator: ".", omittingEmptySubsequences: false) {
            // "lights[1]" is a name, then places in lists.
            let pieces = part.split(separator: "[", omittingEmptySubsequences: false)
            let name = String(pieces[0])
            walked += walked.isEmpty ? name : "." + name
            guard let next = (current as? [String: Any])?[name] else {
                let names = (current as? [String: Any])?.keys.sorted().joined(separator: ", ")
                throw ReadError(description: "nothing at '\(walked)'" + (names.map { " (there: \($0))" } ?? ""))
            }
            current = next
            for piece in pieces.dropFirst() {
                walked += "[" + piece
                guard piece.hasSuffix("]"), let place = Int(piece.dropLast()), let list = current as? [Any],
                      list.indices.contains(place) else {
                    let count = (current as? [Any]).map { " (it has \($0.count))" } ?? " (not a list)"
                    throw ReadError(description: "nothing at '\(walked)'" + count)
                }
                current = list[place]
            }
        }
        return current
    }

    /// One JSON document, its names in order so two replies compare line by line.
    static func text(_ object: [String: Any]) throws -> String {
        // A number JSON can't write (an infinity) raises an exception no `catch` would see.
        guard JSONSerialization.isValidJSONObject(object) else {
            throw ReadError(description: "a value can't be written as JSON")
        }
        let data = try JSONSerialization.data(withJSONObject: object,
                                              options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }
}
