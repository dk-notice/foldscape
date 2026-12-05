import Foundation

/// A run of playback: the cursor's time when it started and the moment it did. The time shown
/// is worked out from the clock whenever something asks (the renderer each frame, the cursor's
/// `TimelineView`), so nothing updates 60 times a second and a slow frame simply skips ahead:
/// the picture keeps to real time. `AppState` holds the run while the timeline plays.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Playback: Equatable {
    var startTime: Double
    var startDate: Date

    /// The time on a timeline `length` seconds long at `date`: the clock's time since the start,
    /// wrapping round at the end when looping and stopping there otherwise.
    func time(at date: Date, length: Double, loops: Bool) -> Double {
        let time = startTime + date.timeIntervalSince(startDate)
        if loops { return time.truncatingRemainder(dividingBy: length) }
        return min(time, length)
    }
}
