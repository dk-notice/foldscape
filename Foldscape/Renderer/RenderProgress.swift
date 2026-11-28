import Foundation
import Observation

/// How far the window's picture has refined, reported by `ViewportRenderer` for the UI to
/// show. Not part of the model: the renderer never writes the scene, only this report.
///
/// The renderer reports every frame, but the published values change at most about ten
/// times a second (and at once on a restart or when the target is reached), so the overlay
/// isn't redrawn 60–120 times a second for a number nobody can read that fast.
@Observable
final class RenderProgress {
    /// Samples per pixel in the picture on screen.
    private(set) var samples = 0
    /// Where refining stops. 1 for the debug views, which are exact after one sample.
    private(set) var target = 0
    /// GPU time for the latest frames, smoothed; nil until the first frame is timed.
    private(set) var millisecondsPerSample: Double?

    @ObservationIgnored private var lastPublished = Date.distantPast
    @ObservationIgnored private var smoothedMilliseconds: Double?

    var isFinished: Bool { samples >= target }

    func report(samples: Int, target: Int) {
        let restarted = samples < self.samples
        let finished = samples >= target
        guard restarted || finished || target != self.target
                || Date().timeIntervalSince(lastPublished) > 0.1 else { return }
        if self.samples != samples { self.samples = samples }
        if self.target != target { self.target = target }
        if millisecondsPerSample != smoothedMilliseconds { millisecondsPerSample = smoothedMilliseconds }
        lastPublished = Date()
    }

    /// One frame's GPU time (one sample plus the present pass). Smoothed over roughly the
    /// last ten frames, so the readout doesn't flicker.
    func recordGPUTime(milliseconds: Double) {
        smoothedMilliseconds = smoothedMilliseconds.map { $0 + 0.1 * (milliseconds - $0) } ?? milliseconds
    }
}
