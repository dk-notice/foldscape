import Foundation

/// A row of the timeline strip (step 38a): the eight tracks shown as five lanes, four named after
/// the inspector's tabs plus Look, which takes Lens and Post out of the Camera tab. A lane shows
/// its tracks' keys merged, and its key edits act on those tracks only.
///
/// Display only: lanes are never stored, so they can be regrouped without touching files or
/// playback (docs/research/timeline-lanes.md, "The design"). `LaneTests` checks that every track
/// is in exactly one lane.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated enum Lane: String, CaseIterable {
    case camera, shape, surface, light, look

    /// The tracks it shows, in `Track.Name` order.
    var tracks: [Track.Name] {
        switch self {
        case .camera: [.camera]
        case .shape: [.placement, .shape]
        case .surface: [.surface]
        case .light: [.lights, .sky]
        case .look: [.lens, .post]
        }
    }
}

nonisolated extension Lane {
    /// Whether it opens into one row per track (step 40a): only a lane of more than one track.
    var opens: Bool { tracks.count > 1 }

    /// The lane that shows `track`.
    static func showing(_ track: Track.Name) -> Lane {
        allCases.first { $0.tracks.contains(track) }!  // every track is in a lane (`LaneTests`)
    }
}
