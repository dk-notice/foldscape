import Foundation

/// Remembers each key's hover list (`Track.Name.changes`) and changed paths (`changedPaths`, for
/// the inspector's marks), so the strip and the inspector can redraw at mouse rate
/// (scrubbing, dragging a key) without comparing every key again. Working out the lists of a
/// ten-key clip with every track keyed took about 15 ms, too slow for every mouse event
/// (`docs/features/rendering.md` on what may run at mouse-event rate).
///
/// Each owner fills only its own half: the strip (`TimelineRuler`) the hover lists, the
/// inspector the changed paths.
///
/// A list is kept by the two keys' ids and checked against their scenes, so a retimed key keeps
/// its list and an edited one is compared again. It is kept while the two keys are neighbours in
/// their track (`forgetKeys(notIn:)` tidies the rest away), however many there are: emptied past 500 entries, as it once
/// was, a clip of 973 key times had most of its keys compared again at every redraw. Not
/// observed: nothing redraws when it fills.
final class KeyChangeCache {
    private struct Pair: Hashable {
        let track: Track.Name
        let before: UUID
        let key: UUID
    }

    private var lists: [Pair: (before: SceneModel, key: SceneModel, lines: [String])] = [:]
    private var pathSets: [Pair: (before: SceneModel, key: SceneModel, paths: Set<String>)] = [:]
    /// The last computed inspector marks, frozen across an active slider drag so inserting a
    /// new key between two existing keys never drops animated dots or hides the dragged row.
    var frozenMarks: SettingMarks?
    /// What changes anywhere in the clip, as last worked out, and the timeline's count of
    /// changes then (`AppState.timelineChanges`).
    private var animated: (changes: Int, paths: Set<String>)?
    /// How many pairs of keys were compared and how often the whole clip was walked for its
    /// animated paths: what the tests count, since the point of this class is work not done.
    private(set) var comparisons = 0
    private(set) var clipWalks = 0
    /// Pairs kept, of both kinds.
    var count: Int { lists.count + pathSets.count }

    /// Every value that changes somewhere in the clip (`Timeline.animatedPaths`), walked again
    /// only when the timeline has changed since (`changes`, the count kept by the `AppState`
    /// the timeline is from, always the same one): the answer depends on the keys alone, and
    /// the inspector asks at every cursor move.
    func animatedPaths(of timeline: Timeline, changes: Int) -> Set<String> {
        if let animated, animated.changes == changes { return animated.paths }
        forgetKeys(notIn: timeline)
        clipWalks += 1
        let paths = timeline.animatedPaths { track, before, key in self.changedPaths(track, before: before, key: key) }
        animated = (changes, paths)
        return paths
    }

    /// Drops the lists of pairs that are no longer neighbours in their track: a key gone from
    /// the clip, or two keys with a new one between them. Only once there are more lists than
    /// the clip has keys: a track of n keys has n − 1 pairs, so a cache that holds only the
    /// clip's own never reaches that and is left alone.
    func forgetKeys(notIn timeline: Timeline) {
        guard max(lists.count, pathSets.count) > timeline.keyCount else { return }
        var neighbours = Set<Pair>()
        for track in timeline.tracks {
            for k in track.keys.indices.dropFirst() {
                neighbours.insert(Pair(track: track.name, before: track.keys[k - 1].id, key: track.keys[k].id))
            }
        }
        lists = lists.filter { neighbours.contains($0.key) }
        pathSets = pathSets.filter { neighbours.contains($0.key) }
    }

    func changes(_ track: Track.Name, before: Track.Key, key: Track.Key, deferUpdates: Bool = false) -> [String] {
        let pair = Pair(track: track, before: before.id, key: key.id)
        if let found = lists[pair], deferUpdates || (found.before == before.scene && found.key == key.scene) {
            return found.lines
        }
        if deferUpdates { return [] }
        comparisons += 1
        let lines = track.changes(from: before.scene, to: key.scene)
        lists[pair] = (before.scene, key.scene, lines)
        return lines
    }

    func changedPaths(_ track: Track.Name, before: Track.Key, key: Track.Key, deferUpdates: Bool = false) -> Set<String> {
        let pair = Pair(track: track, before: before.id, key: key.id)
        if let found = pathSets[pair], deferUpdates || (found.before == before.scene && found.key == key.scene) {
            return found.paths
        }
        if deferUpdates { return [] }
        comparisons += 1
        let paths = track.changedPaths(from: before.scene, to: key.scene)
        pathSets[pair] = (before.scene, key.scene, paths)
        return paths
    }
}
