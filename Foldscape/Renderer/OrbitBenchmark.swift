import Foundation
import QuartzCore

/// Orbits the window's camera at a steady 30° a second for a set time, as if dragged, and
/// writes how many frames reached the screen to `results` (one line per run, appended).
/// It turns the copy of the camera the renderer draws, never the model: when it ends the
/// picture goes back to the scene's camera and refines.
final class OrbitBenchmark {
    nonisolated struct Overrides: Equatable, Sendable {
        var preset: String?
        var previewResolution: PreviewResolution?
        var denoise: Bool?
        var autoQuit = false

        static func fromEnvironment(_ environment: [String: String]) -> Overrides {
            let rawPreset = environment["FOLDSCAPE_BENCHMARK_PRESET"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            let preset = rawPreset?.isEmpty == false ? rawPreset : nil
            let preview = environment["FOLDSCAPE_BENCHMARK_PREVIEW"]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .flatMap(PreviewResolution.init(rawValue:))
            let denoise = parseBool(environment["FOLDSCAPE_BENCHMARK_DENOISE"])
            let autoQuit = parseBool(environment["FOLDSCAPE_BENCHMARK_QUIT"]) ?? false
            return Overrides(preset: preset, previewResolution: preview, denoise: denoise, autoQuit: autoQuit)
        }

        private static func parseBool(_ raw: String?) -> Bool? {
            guard let raw else { return nil }
            switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "on", "yes": return true
            case "0", "false", "off", "no": return false
            default: return nil
            }
        }
    }

    nonisolated struct Metadata: Equatable, Sendable {
        var drawableSize: SIMD2<Int> = .zero
        var previewResolution: PreviewResolution = .auto
        var denoise = true
        var previewScale = 1.0
    }

    static let results = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeOrbitBenchmark.txt")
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
    let autoQuit: Bool
    let resultsURL: URL
    var onFinish: (() -> Void)?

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
    private(set) var lastResultLine: String?

    init(seconds: Double, label: String = "", autoQuit: Bool = false, resultsURL: URL = OrbitBenchmark.results) {
        self.seconds = seconds
        self.label = label
        self.autoQuit = autoQuit
        self.resultsURL = resultsURL
    }

    private nonisolated static func parseSeconds(in environment: [String: String]) -> Double? {
        guard let seconds = environment["FOLDSCAPE_ORBIT_BENCHMARK"].flatMap(Double.init),
              seconds.isFinite, seconds > 0 else { return nil }
        return seconds
    }

    nonisolated static func isRequested(in environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        parseSeconds(in: environment) != nil
    }

    /// A benchmark if the app was opened with `FOLDSCAPE_ORBIT_BENCHMARK` (seconds of orbiting);
    /// nil otherwise. Optional env vars:
    /// - `FOLDSCAPE_BENCHMARK_LABEL` (names the line in `results`)
    /// - `FOLDSCAPE_BENCHMARK_PRESET` (built-in or user preset name, or `"Default"`)
    /// - `FOLDSCAPE_BENCHMARK_PREVIEW` (`auto|full|720p|540p|360p|180p`)
    /// - `FOLDSCAPE_BENCHMARK_DENOISE` (`on|off|1|0|true|false`)
    /// - `FOLDSCAPE_BENCHMARK_QUIT` (`1|true|on|yes` to quit cleanly after writing `results`)
    ///
    /// Not `open -g`: a window behind others gives low numbers.
    ///
    ///     open -n --env FOLDSCAPE_ORBIT_BENCHMARK=8 --env FOLDSCAPE_BENCHMARK_QUIT=1 build/Build/Products/Debug/Foldscape.app
    static func fromEnvironment(_ environment: [String: String] = ProcessInfo.processInfo.environment) -> OrbitBenchmark? {
        guard let seconds = parseSeconds(in: environment) else { return nil }
        let overrides = Overrides.fromEnvironment(environment)
        return OrbitBenchmark(seconds: seconds, label: environment["FOLDSCAPE_BENCHMARK_LABEL"] ?? "",
                              autoQuit: overrides.autoQuit)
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
        let previousScale = metadata.previewScale
        metadata = next
        if measureStart == nil {
            if lastWarmUpScale != next.previewScale {
                lastWarmUpScale = next.previewScale
                lastScaleChangeAt = now
            }
        } else {
            let baseline = lastMeasuredScale ?? previousScale
            if next.previewScale != baseline {
                scaleChanges += 1
                lastMeasuredScale = next.previewScale
            }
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
        let handle = (try? FileHandle(forWritingTo: resultsURL)) ?? {
            FileManager.default.createFile(atPath: resultsURL.path, contents: nil)
            return try? FileHandle(forWritingTo: resultsURL)
        }()
        handle?.seekToEndOfFile()
        handle?.write(Data(line.utf8))
        try? handle?.close()
        if autoQuit, let onFinish {
            Task { @MainActor in onFinish() }
        }
    }
}
