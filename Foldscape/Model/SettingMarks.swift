import Foundation

/// What the inspector marks (step 38c): the values the selected key changes, highlighted, and
/// every value that changes somewhere in the clip, with a red dot. Both are sets of saved-value
/// paths in `SettingName`'s form ("camera.yaw", "lights[1].colour", "placement.position[0]");
/// an inspector row is tagged with the path of what it shows and is marked when a value at or
/// under that path is in the set (`covers`).
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct SettingMarks: Equatable, Sendable {
    /// What the selected key changes against its track's key before; empty with no key selected.
    var changed: Set<String> = []
    /// What changes between any two neighbouring keys of a track.
    var animated: Set<String> = []

    /// Whether `paths` holds `path` or a value under it: "material.dark" covers
    /// "material.dark[1]", "lights[1]" covers "lights[1].brightness", but "post.glow" doesn't cover
    /// "post.glowSize".
    static func covers(_ paths: Set<String>, _ path: String) -> Bool {
        paths.contains { $0 == path || ($0.hasPrefix(path) && [".", "["].contains($0.dropFirst(path.count).first)) }
    }

    /// Whether any of `tags` is covered.
    static func covers(_ paths: Set<String>, any tags: [String]) -> Bool {
        tags.contains { covers(paths, $0) }
    }
}

nonisolated extension Timeline {
    /// One key's changed paths from the key before (`Track.Name.changedPaths`); the inspector
    /// passes a cached one (`KeyChangeCache`).
    typealias ChangedPaths = (Track.Name, _ before: Track.Key, _ key: Track.Key) -> Set<String>

    /// What the keys at `time` in the tracks `names` change against each track's key before. A
    /// track's first key changes nothing: there is nothing before it to compare with.
    func changedPaths(at time: Double, in names: [Track.Name],
                      paths: ChangedPaths = { $0.changedPaths(from: $1.scene, to: $2.scene) }) -> Set<String> {
        var found = Set<String>()
        for name in names {
            let keys = track(name).keys
            guard let k = track(name).keyIndex(at: time), k > 0, keys[k].scene != keys[k - 1].scene else { continue }
            found.formUnion(paths(name, keys[k - 1], keys[k]))
        }
        return found
    }

    /// Every value that changes somewhere in the clip: between any two neighbouring keys of a
    /// track. A track with one key pins its values, so it animates nothing.
    func animatedPaths(paths: ChangedPaths = { $0.changedPaths(from: $1.scene, to: $2.scene) }) -> Set<String> {
        var found = Set<String>()
        for name in Track.Name.allCases {
            let keys = track(name).keys
            for k in keys.indices.dropFirst() where keys[k].scene != keys[k - 1].scene {
                found.formUnion(paths(name, keys[k - 1], keys[k]))
            }
        }
        return found
    }
}
