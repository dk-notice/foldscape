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
/// its list and an edited one is compared again. Not observed: nothing redraws when it fills.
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

    func changes(_ track: Track.Name, before: Track.Key, key: Track.Key, deferUpdates: Bool = false) -> [String] {
        let pair = Pair(track: track, before: before.id, key: key.id)
        if let found = lists[pair], deferUpdates || (found.before == before.scene && found.key == key.scene) {
            return found.lines
        }
        if deferUpdates { return [] }
        // Keys come and go as a clip is edited; past a few hundred, start again rather than keep
        // lists of keys long gone.
        if lists.count > 500 { lists.removeAll() }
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
        if pathSets.count > 500 { pathSets.removeAll() }
        let paths = track.changedPaths(from: before.scene, to: key.scene)
        pathSets[pair] = (before.scene, key.scene, paths)
        return paths
    }
}
