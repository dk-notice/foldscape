import Foundation
import QuartzCore

/// Orbits the window's camera at a steady 30° a second for a set time, as if dragged, and
/// reports how many frames reached the screen as one line (`onFinish`). It turns the copy of the
/// camera the renderer draws, never the model: when it ends the picture goes back to the scene's
/// camera and refines. Asking for one at launch, where the line is written and quitting
/// afterwards are `OrbitBenchmarkRequest`'s and `AppState`'s.
final class OrbitBenchmark {
    nonisolated struct Metadata: Equatable, Sendable {
        var drawableSize: SIMD2<Int> = .zero
        var previewResolution: PreviewResolution = .auto
        var denoise = true
        var previewScale = 1.0
    }

    static let degreesPerSecond = 30.0
    /// Minimum time skipped at the start so pipelines and MetalFX warm up before measuring.
    static let warmUp: CFTimeInterval = 2
    /// Quiet period required after an adaptive preview scale step before measuring starts.
    static let scaleSettleWait: CFTimeInterval = 0.5
    /// Hard upper bound on warm-up if adaptive preview keeps switching steps.
    static let maxWarmUp: CFTimeInterval = 6
    /// Two refreshes of a 60 Hz screen: frames closer than this can replace one another.
    static let replaceableGap: CFTimeInterval = 2.0 / 60

    let seconds: Double
    let label: String
    /// Called once, when the measured time is up, with the result line (`formatResultLine()`).
    /// Whoever asked for the benchmark writes it down and decides what happens next
    /// (`AppState.benchmarkFinished`): the renderer only measures.
    var onFinish: ((String) -> Void)?

    private var start: CFTimeInterval?
    private var measureStart: CFTimeInterval?
    private var lastWarmUpScale: Double?
    private var lastScaleChangeAt: CFTimeInterval?
    private var lastMeasuredScale: Double?
    private(set) var scaleChanges = 0

    private var metadata = Metadata()
    private var presentTimes: [CFTimeInterval] = []
    /// The last frame counted as shown, during warm-up too.
    private var lastShownAt: CFTimeInterval?
    /// How many of `presentTimes` macOS gave no time for (`recordPresentedWithoutTime`).
    private(set) var framesWithoutShownTime = 0
    private var gpuMilliseconds: [Double] = []
    private var sampleGPUMilliseconds: [Double] = []
    private var denoisePresentGPUMilliseconds: [Double] = []
    private(set) var isFinished = false
    /// Whether the first frame has been asked for, which starts the clock.
    var hasStarted: Bool { start != nil }
    private(set) var lastResultLine: String?

    init(seconds: Double, label: String = "") {
        self.seconds = seconds
        self.label = label
    }

    /// The camera to draw at `now`: turned by the time since the first frame.
    func camera(_ camera: OrbitCamera, at now: CFTimeInterval) -> OrbitCamera {
        guard !isFinished else { return camera }
        let start = start ?? now
        self.start = start
        var turned = camera
        turned.yaw += Self.degreesPerSecond * (now - start)
        if measureStart == nil {
            let elapsed = now - start
            let settled = now - (lastScaleChangeAt ?? start) >= Self.scaleSettleWait
            if elapsed >= Self.warmUp && (settled || elapsed >= Self.maxWarmUp) {
                measureStart = now
                lastMeasuredScale = metadata.previewScale
            }
        } else if let measureStart, now - measureStart >= seconds {
            finish()
        }
        return turned
    }

    /// Updates frame metadata and tracks adaptive preview scale changes during warm-up and
    /// measurement. During warm-up a scale change extends the settle wait up to `maxWarmUp`;
    /// during measurement it increments `scaleChanges`.
    func recordFrameMetadata(_ next: Metadata, at now: CFTimeInterval) {
        guard !isFinished else { return }
        metadata = next
        if measureStart == nil {
            if lastWarmUpScale != next.previewScale {
                lastWarmUpScale = next.previewScale
                lastScaleChangeAt = now
            }
        } else if next.previewScale != lastMeasuredScale {  // set when measuring began (`camera(_:at:)`)
            scaleChanges += 1
            lastMeasuredScale = next.previewScale
        }
    }

    private var isMeasuring: Bool {
        measureStart != nil && !isFinished
    }

    func recordPresented(at time: CFTimeInterval) {
        lastShownAt = time
        if isMeasuring { presentTimes.append(time) }
    }

    /// A frame whose drawable came back with `presentedTime == 0`, noticed at `noticedAt` (the
    /// presented handler's own clock reading, a few milliseconds after the GPU finished).
    /// Zero normally means a newer frame replaced it before the screen refreshed, but macOS also
    /// gives zero for most frames of a very slow picture that did reach the screen (seen
    /// 2026-12-21: Fossil Reliquary at 3566×2248, 320 ms a frame, 19 of 24 frames, the picture
    /// turning on screen all the while). Two frames can only share a refresh when they are
    /// closer than one, so a frame further than `replaceableGap` from the last one shown wasn't
    /// replaced: it counts, timed by `noticedAt`.
    func recordPresentedWithoutTime(noticedAt: CFTimeInterval) {
        if let lastShownAt, noticedAt - lastShownAt < Self.replaceableGap { return }
        lastShownAt = noticedAt
        guard isMeasuring else { return }
        presentTimes.append(noticedAt)
        framesWithoutShownTime += 1
    }

    func recordGPUTime(milliseconds: Double,
                       sampleMilliseconds: Double? = nil,
                       denoisePresentMilliseconds: Double? = nil) {
        guard isMeasuring else { return }
        gpuMilliseconds.append(milliseconds)
        if let sampleMilliseconds { sampleGPUMilliseconds.append(sampleMilliseconds) }
        if let denoisePresentMilliseconds { denoisePresentGPUMilliseconds.append(denoisePresentMilliseconds) }
    }

    func formatResultLine() -> String {
        let intervals = zip(presentTimes.dropFirst(), presentTimes).map { $0 - $1 }.sorted()
        let fps = intervals.isEmpty ? 0 : Double(intervals.count) / intervals.reduce(0, +)
        let slowest = intervals.isEmpty ? 0 : intervals[min(intervals.count - 1, intervals.count * 95 / 100)] * 1000
        func median(_ values: [Double]) -> Double {
            guard !values.isEmpty else { return 0 }
            let sorted = values.sorted()
            return sorted[sorted.count / 2]
        }
        let gpuMedian = median(gpuMilliseconds)
        let sampleMedian = median(sampleGPUMilliseconds)
        let denoisePresentMedian = median(denoisePresentGPUMilliseconds)
        let settledScale = lastMeasuredScale ?? metadata.previewScale
        let sizeText = "\(metadata.drawableSize.x)x\(metadata.drawableSize.y)"
        let denoiseText = metadata.denoise ? "on" : "off"
        // Said only when it happened, so a line from a fast scene reads as before.
        let untimed = framesWithoutShownTime > 0 ? " (\(framesWithoutShownTime) without a shown-time)" : ""
        return String(
            format: "%@ | drawable=%@ | preview=%@ | denoise=%@ | scale=%.2f (changes %d) | %.1f fps | p95 %.1f ms | GPU %.1f ms (sample %.1f ms, denoise+present %.1f ms) | %d frames%@\n",
            label, sizeText, metadata.previewResolution.rawValue, denoiseText,
            settledScale, scaleChanges, fps, slowest, gpuMedian, sampleMedian, denoisePresentMedian,
            presentTimes.count, untimed
        )
    }

    private func finish() {
        isFinished = true
        let line = formatResultLine()
        lastResultLine = line
        onFinish?(line)
    }
}
