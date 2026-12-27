import Foundation

/// Building the `AppState` a launch starts with: the user's own preferences, or a throwaway set
/// for a `--control` or benchmark launch.
extension AppState {
    /// Builds the launch `AppState` (normal launches use `standardDefaults` and Open Recent;
    /// `--control` and `FOLDSCAPE_ORBIT_BENCHMARK` launches isolate preferences in an ephemeral
    /// suite, keep saved palettes in a temporary folder and skip Open Recent).
    static func forLaunch(controlSocketPath: String? = ControlChannel.launchSocketPath(),
                          presetLibrary: PresetLibrary = .standard,
                          standardDefaults: UserDefaults = .standard,
                          environment: [String: String] = ProcessInfo.processInfo.environment) -> AppState {
        let benchmark = OrbitBenchmarkRequest(environment: environment)
        let benchmarkRequested = benchmark != nil
        let state: AppState
        if controlSocketPath != nil || benchmarkRequested {
            let prefix = controlSocketPath != nil ? "control" : "benchmark"
            let suiteName = "io.github.dk-notice.Foldscape.\(prefix).\(UUID().uuidString)"
            let defaults = UserDefaults(suiteName: suiteName) ?? UserDefaults()
            defaults.removePersistentDomain(forName: suiteName)
            // Palettes saved while an agent or a benchmark drives the app go to a folder of
            // their own, never among the user's.
            let palettesFolder = FileManager.default.temporaryDirectory
                .appending(path: "\(suiteName).Palettes", directoryHint: .isDirectory)
            state = AppState(
                presetLibrary: presetLibrary,
                // Its Move to Trash deletes: nothing of a throwaway folder belongs in the
                // user's Trash.
                paletteLibrary: PaletteLibrary(folder: palettesFolder, trashItem: { url in
                    try FileManager.default.removeItem(at: url)
                    return nil
                }),
                userDefaults: defaults,
                recordsRecentFiles: false,
                ephemeralDefaultsSuiteName: suiteName,
                ephemeralPalettesFolder: palettesFolder
            )
            if controlSocketPath != nil {
                state.controlRegister = ControlRegister()
                state.tracksModalAlerts = true
            }
        } else {
            state = AppState(presetLibrary: presetLibrary, userDefaults: standardDefaults)
        }
        if let benchmark {
            state.benchmarkRequest = benchmark
            state.applyBenchmarkOverrides(benchmark.overrides, environment: environment)
        }
        return state
    }

    /// The benchmark's time is up: its line goes to the results file, and a launch that asked to
    /// quit afterwards does (a turn later: this is called from inside a frame's drawing).
    func benchmarkFinished(_ line: String) {
        guard let benchmarkRequest else { return }
        benchmarkRequest.write(line)
        if benchmarkRequest.overrides.autoQuit {
            Task { @MainActor in requestBenchmarkQuit?() }
        }
    }

    /// Applies launch-time `FOLDSCAPE_BENCHMARK_*` overrides (preset, preview mode, denoise).
    /// Only used when `FOLDSCAPE_ORBIT_BENCHMARK` is set, on an isolated `UserDefaults` suite.
    private func applyBenchmarkOverrides(_ overrides: OrbitBenchmarkRequest.Overrides,
                                         environment: [String: String]) {
        if let rawPreview = environment["FOLDSCAPE_BENCHMARK_PREVIEW"]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawPreview.isEmpty, overrides.previewResolution == nil {
            FileHandle.standardError.write(Data("OrbitBenchmark: invalid preview mode '\(rawPreview)'\n".utf8))
        }
        if let rawDenoise = environment["FOLDSCAPE_BENCHMARK_DENOISE"]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawDenoise.isEmpty, overrides.denoise == nil {
            FileHandle.standardError.write(Data("OrbitBenchmark: invalid denoise value '\(rawDenoise)'\n".utf8))
        }
        if let previewResolution = overrides.previewResolution {
            viewport.previewResolution = previewResolution
        }
        if let denoise = overrides.denoise {
            viewport.denoise = denoise
        }
        if let presetName = overrides.preset, presetName.lowercased() != "default" {
            if let match = studio.preset(named: presetName) {
                load(match.scene, from: nil, actionName: "Load \(match.name)", countsAsSaved: true)
            } else {
                FileHandle.standardError.write(Data("OrbitBenchmark: unknown preset '\(presetName)' (falling back to Default)\n".utf8))
            }
        }
    }
}
