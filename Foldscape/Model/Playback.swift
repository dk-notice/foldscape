import Foundation

/// A run of playback: the cursor's time when it started and the monotonic instant it did. The time
/// shown is worked out from the monotonic clock whenever something asks (the renderer each frame,
/// the cursor's `ClockLayerView`), so nothing updates 60 times a second, a slow frame simply skips
/// ahead, and wall-clock adjustments (NTP, DST) can never make time jump backwards. `AppState`
/// holds the run while the timeline plays.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Playback: Equatable {
    var startTime: Double
    var startInstant: ContinuousClock.Instant

    /// The time on a timeline `length` seconds long at `instant`: the monotonic clock's elapsed
    /// time since the start, wrapping round at the end when looping and stopping there otherwise.
    func time(at instant: ContinuousClock.Instant, length: Double, loops: Bool) -> Double {
        let elapsed = max(startInstant.duration(to: instant).seconds, 0)
        let time = startTime + elapsed
        if loops { return time.truncatingRemainder(dividingBy: length) }
        return min(time, length)
    }
}

nonisolated private extension Duration {
    var seconds: Double {
        Double(components.seconds) + Double(components.attoseconds) * 1e-18
    }
}
