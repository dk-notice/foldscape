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
        previewScale = value("PREVIEW_SCALE").flatMap(Int.init).map { min(max($0, 1), 3) } ?? 2
        marchRelaxation = value("RELAXATION").flatMap(Float.init).map { min(max($0, 1), 2) } ?? 1
        previewBounces = value("PREVIEW_BOUNCES").flatMap(Int.init)
        groupWidth = value("GROUP_WIDTH").flatMap(Int.init).map { min(max($0, 1), 32) }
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
