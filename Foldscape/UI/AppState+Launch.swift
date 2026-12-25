import Foundation

/// Building the `AppState` a launch starts with: the user's own preferences, or a throwaway set
/// for a `--control` or benchmark launch.
extension AppState {
    /// Builds the launch `AppState` (normal launches use `standardDefaults` and Open Recent;
    /// `--control` and `FOLDSCAPE_ORBIT_BENCHMARK` launches isolate preferences in an ephemeral
    /// suite and skip Open Recent).
    static func forLaunch(controlSocketPath: String? = ControlChannel.launchSocketPath(),
                          presetLibrary: PresetLibrary = .standard,
                          standardDefaults: UserDefaults = .standard,
                          environment: [String: String] = ProcessInfo.processInfo.environment) -> AppState {
        let benchmarkRequested = OrbitBenchmark.isRequested(in: environment)
        let state: AppState
        if controlSocketPath != nil || benchmarkRequested {
            let prefix = controlSocketPath != nil ? "control" : "benchmark"
            let suiteName = "io.github.dk-notice.Foldscape.\(prefix).\(UUID().uuidString)"
            let defaults = UserDefaults(suiteName: suiteName) ?? UserDefaults()
            defaults.removePersistentDomain(forName: suiteName)
            state = AppState(
                presetLibrary: presetLibrary,
                userDefaults: defaults,
                recordsRecentFiles: false,
                ephemeralDefaultsSuiteName: suiteName
            )
            if controlSocketPath != nil {
                state.controlRegister = ControlRegister()
                state.tracksModalAlerts = true
            }
        } else {
            state = AppState(presetLibrary: presetLibrary, userDefaults: standardDefaults)
        }
        if benchmarkRequested {
            state.applyBenchmarkOverrides(OrbitBenchmark.Overrides.fromEnvironment(environment),
                                          environment: environment)
        }
        return state
    }

    /// Applies launch-time `FOLDSCAPE_BENCHMARK_*` overrides (preset, preview mode, denoise).
    /// Only used when `FOLDSCAPE_ORBIT_BENCHMARK` is set, on an isolated `UserDefaults` suite.
    func applyBenchmarkOverrides(_ overrides: OrbitBenchmark.Overrides,
                                 environment: [String: String] = [:]) {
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
