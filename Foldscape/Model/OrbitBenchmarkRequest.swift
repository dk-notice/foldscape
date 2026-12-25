import Foundation

/// A launch that asks for the window's frame-rate benchmark (the renderer's `OrbitBenchmark`):
/// the app was opened with `FOLDSCAPE_ORBIT_BENCHMARK` set to the seconds of orbiting to
/// measure. Optional environment values:
/// - `FOLDSCAPE_BENCHMARK_LABEL` (names the line in `results`)
/// - `FOLDSCAPE_BENCHMARK_PRESET` (built-in or user preset name, or `"Default"`)
/// - `FOLDSCAPE_BENCHMARK_PREVIEW` (`auto|full|720p|540p|360p|180p`)
/// - `FOLDSCAPE_BENCHMARK_DENOISE` (`on|off|1|0|true|false`)
/// - `FOLDSCAPE_BENCHMARK_QUIT` (`1|true|on|yes` to quit cleanly after writing `results`)
///
/// Not `open -g`: a window behind others gives low numbers.
///
///     open -n --env FOLDSCAPE_ORBIT_BENCHMARK=8 --env FOLDSCAPE_BENCHMARK_QUIT=1 build/Build/Products/Debug/Foldscape.app
///
/// `scripts/benchmark.sh` runs the usual scenes this way.
nonisolated struct OrbitBenchmarkRequest: Equatable, Sendable {
    /// What the launch changes before measuring, and whether it quits afterwards.
    struct Overrides: Equatable, Sendable {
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

    /// Where every run's line is appended.
    static let results = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeOrbitBenchmark.txt")

    var seconds: Double
    var label = ""
    var overrides = Overrides()
    var resultsURL = OrbitBenchmarkRequest.results

    init(seconds: Double, label: String = "", overrides: Overrides = Overrides(),
         resultsURL: URL = OrbitBenchmarkRequest.results) {
        self.seconds = seconds
        self.label = label
        self.overrides = overrides
        self.resultsURL = resultsURL
    }

    /// The request the environment holds; nil when none was asked for (no seconds, or not a
    /// positive number).
    init?(environment: [String: String] = ProcessInfo.processInfo.environment) {
        guard let seconds = environment["FOLDSCAPE_ORBIT_BENCHMARK"].flatMap(Double.init),
              seconds.isFinite, seconds > 0 else { return nil }
        self.init(seconds: seconds, label: environment["FOLDSCAPE_BENCHMARK_LABEL"] ?? "",
                  overrides: .fromEnvironment(environment))
    }

    static func isRequested(in environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        OrbitBenchmarkRequest(environment: environment) != nil
    }

    /// Appends a run's result line to `resultsURL`, making the file if it isn't there.
    func write(_ line: String) {
        let handle = (try? FileHandle(forWritingTo: resultsURL)) ?? {
            FileManager.default.createFile(atPath: resultsURL.path, contents: nil)
            return try? FileHandle(forWritingTo: resultsURL)
        }()
        handle?.seekToEndOfFile()
        handle?.write(Data(line.utf8))
        try? handle?.close()
    }
}
