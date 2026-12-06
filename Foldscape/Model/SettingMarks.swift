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

    /// Compared afresh each time: what the tests and an uncached caller use.
    static func exactPaths(_ name: Track.Name, _ before: Track.Key, _ key: Track.Key) -> Set<String> {
        name.changedPaths(from: before.scene, to: key.scene)
    }

    /// What the keys at `time` in the tracks `names` change against each track's key before. A
    /// track's first key changes nothing: there is nothing before it to compare with.
    func changedPaths(at time: Double, in names: [Track.Name], paths: ChangedPaths = exactPaths) -> Set<String> {
        var found = Set<String>()
        for name in names {
            guard let k = track(name).keyIndex(at: time), track(name).moves(into: k) else { continue }
            found.formUnion(stepPaths(name, into: k, paths))
        }
        return found
    }

    /// What changes on the way into key `k` of track `name`: its settings, and whole turns.
    private func stepPaths(_ name: Track.Name, into k: Int, _ paths: ChangedPaths) -> Set<String> {
        let keys = track(name).keys
        return paths(name, keys[k - 1], keys[k]).union(Self.turnedPaths(name, keys[k - 1], keys[k]))
    }

    /// What whole turns from `before` to `key` change, keys equal or not (step 38d): the
    /// camera's yaw; the shape's turn about y, or all three of its angles when either key is
    /// tilted (a spin about the up axis then moves every angle).
    static func turnedPaths(_ name: Track.Name, _ before: Track.Key, _ key: Track.Key) -> Set<String> {
        guard before.turns != 0 else { return [] }
        switch name {
        case .camera:
            return ["camera.yaw"]
        case .placement:
            let tilted = [before, key].contains { $0.scene.placement.rotation.x != 0 || $0.scene.placement.rotation.z != 0 }
            return tilted ? ["placement.rotation[0]", "placement.rotation[1]", "placement.rotation[2]"] : ["placement.rotation[1]"]
        default:
            return []
        }
    }

    /// Every value that changes somewhere in the clip: between any two neighbouring keys of a
    /// track. A track with one key pins its values, so it animates nothing.
    func animatedPaths(paths: ChangedPaths = exactPaths) -> Set<String> {
        var found = Set<String>()
        for name in Track.Name.allCases {
            for k in track(name).keys.indices.dropFirst() where track(name).moves(into: k) {
                found.formUnion(stepPaths(name, into: k, paths))
            }
        }
        return found
    }
}
