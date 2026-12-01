import Foundation
import QuartzCore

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
