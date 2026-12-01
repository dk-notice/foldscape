import Foundation
import QuartzCore

/// Step 18a's speed experiments for the window, read once from environment variables, so a
/// build can be timed with each candidate without a menu for it. All off unless set; 18b
/// keeps the winners as real settings and removes this.
///
///     open -g --env FOLDSCAPE_ORBIT_BENCHMARK=10 --env FOLDSCAPE_FPS=120 Foldscape.app
///
/// - `FOLDSCAPE_FPS`: the window's frame-rate cap (`MTKView.preferredFramesPerSecond`, 60 unless set).
/// - `FOLDSCAPE_FRAMES_IN_FLIGHT`: frames the window may have on the GPU at once (1 unless set).
/// - `FOLDSCAPE_PREVIEW_SCALE`: window pixels per preview pixel along each axis (2 unless set; MetalFX allows 3).
/// - `FOLDSCAPE_RELAXATION`: over-relaxed marching for preview frames (1 unless set).
/// - `FOLDSCAPE_PREVIEW_BOUNCES`: at most this many bounces in preview frames.
/// - `FOLDSCAPE_GROUP_WIDTH`: the main kernel's thread-group width (`Renderer.sampleGroupWidth`).
/// - `FOLDSCAPE_ORBIT_BENCHMARK`: seconds of automatic orbiting (`OrbitBenchmark`).
/// - `FOLDSCAPE_BENCHMARK_LABEL`: names the benchmark's line in the results file.
struct SpeedExperiment {
    var framesPerSecond: Int?
    var framesInFlight = 1
    var previewScale = 2
    var marchRelaxation: Float = 1
    var previewBounces: Int?
    var groupWidth: Int?
    var benchmarkSeconds: Double?
    var label = ""

    static let current = SpeedExperiment(environment: ProcessInfo.processInfo.environment)

    init(environment: [String: String]) {
        func value(_ name: String) -> String? { environment["FOLDSCAPE_" + name] }
        framesPerSecond = value("FPS").flatMap(Int.init)
        framesInFlight = value("FRAMES_IN_FLIGHT").flatMap(Int.init).map { min(max($0, 1), 3) } ?? 1
        previewScale = value("PREVIEW_SCALE").flatMap(Int.init).map { min(max($0, 1), 4) } ?? 2
        marchRelaxation = value("RELAXATION").flatMap(Float.init).map { min(max($0, 1), 2) } ?? 1
        previewBounces = value("PREVIEW_BOUNCES").flatMap(Int.init)
        groupWidth = value("GROUP_WIDTH").flatMap(Int.init)
        benchmarkSeconds = value("ORBIT_BENCHMARK").flatMap(Double.init)
        label = value("BENCHMARK_LABEL") ?? ""
    }

    /// One line describing the settings, for the results file.
    var summary: String {
        "fps cap \(framesPerSecond.map(String.init) ?? "60"), in flight \(framesInFlight), preview 1/\(previewScale), "
            + "relaxation \(marchRelaxation), bounces \(previewBounces.map(String.init) ?? "scene"), "
            + "group width \(groupWidth.map(String.init) ?? "32")"
    }
}

/// Orbits the window's camera at a steady 30° a second for a set time, as if dragged, and
/// writes how many frames reached the screen to `results` (one line per run, appended).
/// It turns the copy of the camera the renderer draws, never the model: when it ends the
/// picture goes back to the scene's camera and refines.
final class OrbitBenchmark {
    static let results = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeOrbitBenchmark.txt")
    static let degreesPerSecond = 30.0
    /// Skipped at the start: pipelines and the denoiser warm up.
    static let warmUp: CFTimeInterval = 1

    let seconds: Double
    private var start: CFTimeInterval?
    private var presentTimes: [CFTimeInterval] = []
    private var gpuMilliseconds: [Double] = []
    private(set) var isFinished = false

    init(seconds: Double) { self.seconds = seconds }

    /// The camera to draw at `now`: turned by the time since the first frame.
    func camera(_ camera: OrbitCamera, at now: CFTimeInterval) -> OrbitCamera {
        guard !isFinished else { return camera }
        let start = start ?? now
        self.start = start
        var turned = camera
        turned.yaw += Self.degreesPerSecond * (now - start)
        if now - start > Self.warmUp + seconds { finish() }
        return turned
    }

    private var isMeasuring: Bool {
        guard let start, !isFinished else { return false }
        return CACurrentMediaTime() - start > Self.warmUp
    }

    func recordPresented(at time: CFTimeInterval) {
        if isMeasuring { presentTimes.append(time) }
    }

    func recordGPUTime(milliseconds: Double) {
        if isMeasuring { gpuMilliseconds.append(milliseconds) }
    }

    private func finish() {
        isFinished = true
        let intervals = zip(presentTimes.dropFirst(), presentTimes).map { $0 - $1 }.sorted()
        let fps = intervals.isEmpty ? 0 : Double(intervals.count) / intervals.reduce(0, +)
        let slowest = intervals.isEmpty ? 0 : intervals[min(intervals.count - 1, intervals.count * 95 / 100)] * 1000
        let gpu = gpuMilliseconds.sorted()
        let gpuMedian = gpu.isEmpty ? 0 : gpu[gpu.count / 2]
        let experiment = SpeedExperiment.current
        let line = String(format: "%@ | %.1f fps | 95th-percentile frame gap %.1f ms | GPU median %.1f ms | %d frames | %@\n",
                          experiment.label, fps, slowest, gpuMedian, presentTimes.count, experiment.summary)
        let handle = (try? FileHandle(forWritingTo: Self.results)) ?? {
            FileManager.default.createFile(atPath: Self.results.path, contents: nil)
            return try? FileHandle(forWritingTo: Self.results)
        }()
        handle?.seekToEndOfFile()
        handle?.write(Data(line.utf8))
        try? handle?.close()
    }
}
