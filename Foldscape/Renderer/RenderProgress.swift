import Foundation
import Observation

/// How far the window's picture has refined, reported by `ViewportRenderer` for the UI to
/// show. Not part of the model: the renderer never writes the scene, only this report.
///
/// The renderer reports every frame, but the published values change at most about ten
/// times a second (and at once on a restart, a switch between preview and refine, or when
/// the target is reached), so the overlay isn't redrawn 60–120 times a second for a number
/// nobody can read that fast.
@Observable
final class RenderProgress {
    /// Samples per pixel in the picture on screen.
    private(set) var samples = 0
    /// Where refining stops. 1 for the debug views, which are exact after one sample.
    private(set) var target = 0
    /// True while the quick low-resolution preview is showing (something just changed).
    private(set) var isPreview = false
    /// GPU time per frame (one sample plus the present pass) in the current mode, smoothed;
    /// nil until a frame in this mode has been timed.
    private(set) var millisecondsPerSample: Double?

    @ObservationIgnored private var lastPublished = Date.distantPast
    /// Kept apart for the two modes, so the readout after a switch isn't a blend of both.
    @ObservationIgnored private var smoothedMilliseconds: [Bool: Double] = [:]

    var isFinished: Bool { !isPreview && samples >= target }

    func report(samples: Int, target: Int, isPreview: Bool) {
        let restarted = samples < self.samples
        let finished = !isPreview && samples >= target
        guard restarted || finished || target != self.target || isPreview != self.isPreview
                || Date().timeIntervalSince(lastPublished) > 0.1 else { return }
        if self.samples != samples { self.samples = samples }
        if self.target != target { self.target = target }
        if self.isPreview != isPreview { self.isPreview = isPreview }
        let milliseconds = smoothedMilliseconds[isPreview]
        if millisecondsPerSample != milliseconds { millisecondsPerSample = milliseconds }
        lastPublished = Date()
    }

    /// One frame's GPU time. Smoothed over roughly the last ten frames, so the readout
    /// doesn't flicker.
    func recordGPUTime(milliseconds: Double, isPreview: Bool) {
        smoothedMilliseconds[isPreview] = smoothedMilliseconds[isPreview].map { $0 + 0.1 * (milliseconds - $0) }
            ?? milliseconds
    }
}
