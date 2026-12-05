import Foundation

/// Timelines saved before step 37a: keys that each hold the whole scene. Converted on load.
nonisolated extension Timeline {
    /// One key of an old timeline, as it was saved.
    struct WholeSceneKey: Decodable {
        var id: UUID
        var time: Double
        var easing: Easing
        var scene: SceneModel

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
            time = try c.decodeIfPresent(Double.self, forKey: .time) ?? 0
            // An unknown easing (from a newer version) falls back to steady.
            easing = (try? c.decodeIfPresent(Easing.self, forKey: .easing)) ?? .steady
            scene = try c.decodeIfPresent(SceneModel.self, forKey: .scene) ?? SceneModel()
        }

        private enum CodingKeys: String, CodingKey { case id, time, easing, scene }
    }

    /// Each old key becomes a key in every track, at the same time and with the same easing.
    /// Then a key equal to its neighbours on both sides is dropped, and a track whose keys are all
    /// equal keeps only its first. The clip plays exactly as before: between two equal keys a
    /// track stays still whatever the easing, and on the smooth camera path a key's slope is 0
    /// beside a still stretch with or without the dropped key (`MonotoneCubic.slope`).
    /// Ids come from the old key's and the track (`UUID(convertedFrom:track:)`), the same each load.
    static func converted(_ old: [WholeSceneKey]) -> [Track] {
        let old = old.sorted { $0.time < $1.time }
        return Track.Name.allCases.map { name in
            let keys = old.map {
                Track.Key(id: UUID(convertedFrom: $0.id, track: name), time: $0.time, easing: $0.easing,
                          scene: name.isolated($0.scene))
            }
            var kept = keys.indices.filter { i in
                i == 0 || i == keys.count - 1 || !(keys[i - 1].scene == keys[i].scene && keys[i].scene == keys[i + 1].scene)
            }.map { keys[$0] }
            if kept.allSatisfy({ $0.scene == kept[0].scene }) { kept = Array(kept.prefix(1)) }
            return Track(name: name, keys: kept)
        }
    }
}
