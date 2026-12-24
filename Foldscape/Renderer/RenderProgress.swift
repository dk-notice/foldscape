import Foundation
import Observation
import QuartzCore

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
    /// Preview frames reaching the screen per second while something moves, smoothed; nil
    /// until two have been shown in a row. Measured from when each frame was actually shown,
    /// so it counts what the eye sees, not just how long the GPU took.
    private(set) var framesPerSecond: Double?
    /// The window's picture in pixels (the final render's "Window size").
    private(set) var pixelSize = SIMD2(1, 1)
    /// Window pixels per preview pixel along each axis (`PreviewSize`): 2 is half size.
    private(set) var previewScale = 2.0
    /// Active moving-preview resolution mode (Auto, Full, or fixed 720p–180p).
    private(set) var previewResolution = PreviewResolution.auto

    /// True while the window is waiting for a kernel to compile and still shows the last picture
    /// (`ViewportRenderer.kernelsAreReady`).
    private(set) var isPreparingShader = false

    @ObservationIgnored private var lastPublished: CFTimeInterval = 0
    /// When the window last drew (reported), unthrottled.
    @ObservationIgnored private var lastReport: CFTimeInterval = 0

    /// True while the window is following the mouse: in preview and still drawing. A window
    /// that stops drawing mid-preview (minimised, on another Space) never leaves preview, so
    /// without the time check a final render waiting on it would wait forever.
    var isFollowingTheMouse: Bool { isPreview && CACurrentMediaTime() - lastReport < 0.5 }
    /// Kept apart for the two modes, so the readout after a switch isn't a blend of both.
    @ObservationIgnored private var smoothedMilliseconds: [Bool: Double] = [:]

    var isFinished: Bool { !isPreview && samples >= target }

    func report(samples: Int, target: Int, isPreview: Bool, pixelSize: SIMD2<Int>,
                previewScale: Double, previewResolution: PreviewResolution = .auto) {
        let now = CACurrentMediaTime()
        lastReport = now
        if self.pixelSize != pixelSize { self.pixelSize = pixelSize }
        if self.previewScale != previewScale { self.previewScale = previewScale }
        if self.previewResolution != previewResolution { self.previewResolution = previewResolution }
        let restarted = samples < self.samples
        let finished = !isPreview && samples >= target
        guard restarted || finished || target != self.target || isPreview != self.isPreview
                || now - lastPublished > 0.1 else { return }
        if self.samples != samples { self.samples = samples }
        if self.target != target { self.target = target }
        if self.isPreview != isPreview { self.isPreview = isPreview }
        let milliseconds = smoothedMilliseconds[isPreview]
        if millisecondsPerSample != milliseconds { millisecondsPerSample = milliseconds }
        let rate = smoothedPresentInterval.map { 1 / $0 }
        if framesPerSecond != rate { framesPerSecond = rate }
        lastPublished = now
    }

    /// Asked every frame; published only when it changes.
    func reportPreparingShader(_ preparing: Bool) {
        if isPreparingShader != preparing { isPreparingShader = preparing }
    }

    /// One frame's GPU time. Smoothed over roughly the last ten frames, so the readout
    /// doesn't flicker.
    func recordGPUTime(milliseconds: Double, isPreview: Bool) {
        smoothedMilliseconds[isPreview] = smoothedMilliseconds[isPreview].map { $0 + 0.1 * (milliseconds - $0) }
            ?? milliseconds
    }

    @ObservationIgnored private var lastPresentTime: CFTimeInterval?
    @ObservationIgnored private var smoothedPresentInterval: Double?

    /// A preview frame reached the screen at `time` (`CAMetalDrawable.presentedTime`). A gap
    /// longer than a quarter of a second is a pause between drags, not a slow frame: it starts
    /// a fresh average, so a new drag doesn't show the last one's rate.
    func recordPreviewPresented(at time: CFTimeInterval) {
        defer { lastPresentTime = time }
        guard let last = lastPresentTime, time > last, time - last < 0.25 else {
            smoothedPresentInterval = nil
            return
        }
        let interval = time - last
        smoothedPresentInterval = smoothedPresentInterval.map { $0 + 0.1 * (interval - $0) } ?? interval
    }
}
