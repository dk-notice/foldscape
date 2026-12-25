import Foundation
import Testing
@testable import Foldscape

@MainActor
@Suite(.tags(.model))
struct OrbitBenchmarkTests {
    @Test func parsesEnvironmentOverridesAndDefaults() {
        #expect(OrbitBenchmark.isRequested(in: [:]) == false)
        #expect(OrbitBenchmark.isRequested(in: ["FOLDSCAPE_ORBIT_BENCHMARK": "0"]) == false)
        #expect(OrbitBenchmark.isRequested(in: ["FOLDSCAPE_ORBIT_BENCHMARK": "-5"]) == false)
        #expect(OrbitBenchmark.isRequested(in: ["FOLDSCAPE_ORBIT_BENCHMARK": "inf"]) == false)
        #expect(OrbitBenchmark.isRequested(in: ["FOLDSCAPE_ORBIT_BENCHMARK": "8"]))

        let overrides = OrbitBenchmark.Overrides.fromEnvironment([
            "FOLDSCAPE_BENCHMARK_PRESET": "  Gossamer Cage  ",
            "FOLDSCAPE_BENCHMARK_PREVIEW": "FULL",
            "FOLDSCAPE_BENCHMARK_DENOISE": "off",
            "FOLDSCAPE_BENCHMARK_QUIT": "1",
        ])
        #expect(overrides.preset == "Gossamer Cage")
        #expect(overrides.previewResolution == .full)
        #expect(overrides.denoise == false)
        #expect(overrides.autoQuit)

        let invalid = OrbitBenchmark.Overrides.fromEnvironment([
            "FOLDSCAPE_BENCHMARK_PRESET": "   ",
            "FOLDSCAPE_BENCHMARK_PREVIEW": "8k",
            "FOLDSCAPE_BENCHMARK_DENOISE": "maybe",
        ])
        #expect(invalid.preset == nil)
        #expect(invalid.previewResolution == nil)
        #expect(invalid.denoise == nil)
        #expect(invalid.autoQuit == false)

        let benchmark = OrbitBenchmark.fromEnvironment([
            "FOLDSCAPE_ORBIT_BENCHMARK": "6",
            "FOLDSCAPE_BENCHMARK_LABEL": "test-run",
            "FOLDSCAPE_BENCHMARK_QUIT": "true",
        ])
        #expect(benchmark?.seconds == 6)
        #expect(benchmark?.label == "test-run")
        #expect(benchmark?.autoQuit == true)
    }

    @Test func warmUpWaitsForTwoSecondsAndSettlesAfterAdaptiveScaleChanges() {
        let dir = FileManager.default.temporaryDirectory
        let url = dir.appending(path: "foldscape-bench-settle-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: url) }

        let bench = OrbitBenchmark(seconds: 2, label: "auto-settle", resultsURL: url)
        let camera = OrbitCamera()

        // First frame at t = 0 starts warm-up; scale shifts at t = 1.75 s so measurement waits until 2.25 s.
        _ = bench.camera(camera, at: 0)
        bench.recordFrameMetadata(OrbitBenchmark.Metadata(drawableSize: SIMD2(2880, 1860),
                                                          previewResolution: .auto,
                                                          denoise: true,
                                                          previewScale: 2.0),
                                  at: 0)
        bench.recordGPUTime(milliseconds: 99, sampleMilliseconds: 90, denoisePresentMilliseconds: 9)

        _ = bench.camera(camera, at: 1.75)
        bench.recordFrameMetadata(OrbitBenchmark.Metadata(drawableSize: SIMD2(2880, 1860),
                                                          previewResolution: .auto,
                                                          denoise: true,
                                                          previewScale: 2.5),
                                  at: 1.75)
        // At t = 2.0 s, warmUp has elapsed but scaleSettleWait (0.5 s) has not.
        _ = bench.camera(camera, at: 2.0)
        bench.recordGPUTime(milliseconds: 88, sampleMilliseconds: 80, denoisePresentMilliseconds: 8)
        bench.recordPresented(at: 2.0)

        // At t = 2.25 s, scale has settled -> measurement begins.
        _ = bench.camera(camera, at: 2.25)
        bench.recordPresented(at: 2.25)
        bench.recordPresented(at: 2.30)
        bench.recordGPUTime(milliseconds: 12.0, sampleMilliseconds: 10.0, denoisePresentMilliseconds: 2.0)

        // One scale change during measurement increments scaleChanges.
        bench.recordFrameMetadata(OrbitBenchmark.Metadata(drawableSize: SIMD2(2880, 1860),
                                                          previewResolution: .auto,
                                                          denoise: true,
                                                          previewScale: 2.75),
                                  at: 3.0)
        _ = bench.camera(camera, at: 4.25)

        #expect(bench.isFinished)
        #expect(bench.scaleChanges == 1)
        let line = bench.lastResultLine ?? ""
        #expect(line.contains("scale=2.75 (changes 1)"))
        #expect(line.contains("GPU 12.0 ms (sample 10.0 ms, denoise+present 2.0 ms)"))
        #expect(line.contains("2 frames"))
    }

    /// macOS gives no shown-time for most frames of a very slow picture, though they reach the
    /// screen (Fossil Reliquary at full size, 320 ms a frame, logged "0 frames").
    @Test func slowFramesWithoutAShownTimeAreCountedAndFastOnesAreDropped() {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "foldscape-bench-untimed-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: url) }

        let bench = OrbitBenchmark(seconds: 2, label: "slow", resultsURL: url)
        let camera = OrbitCamera()
        _ = bench.camera(camera, at: 0)
        _ = bench.camera(camera, at: OrbitBenchmark.warmUp)  // measuring from here

        // Four frames 0.25 s apart; macOS times only the second.
        bench.recordPresentedWithoutTime(noticedAt: 2.25)
        bench.recordPresented(at: 2.5)
        bench.recordPresentedWithoutTime(noticedAt: 2.75)
        bench.recordPresentedWithoutTime(noticedAt: 3.0)
        // Really dropped: 8 ms after a frame that was shown, so the next refresh took its place.
        bench.recordPresented(at: 3.25)
        bench.recordPresentedWithoutTime(noticedAt: 3.258)

        _ = bench.camera(camera, at: OrbitBenchmark.warmUp + 2)
        #expect(bench.isFinished)
        #expect(bench.framesWithoutShownTime == 3)
        let line = bench.lastResultLine ?? ""
        #expect(line.contains("| 4.0 fps |"))
        #expect(line.contains("| 5 frames (3 without a shown-time)\n"))
    }

    @Test func oscillatingWarmUpCapsAtMaxWarmUp() {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "foldscape-bench-cap-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: url) }

        let bench = OrbitBenchmark(seconds: 1, label: "oscillating", resultsURL: url)
        let camera = OrbitCamera()
        // Flip scale every 0.3 s (shorter than scaleSettleWait = 0.5 s) through maxWarmUp = 6.0 s.
        var step = 0
        var t = 0.0
        while t < OrbitBenchmark.maxWarmUp {
            let scale = step.isMultiple(of: 2) ? 2.0 : 2.25
            bench.recordFrameMetadata(OrbitBenchmark.Metadata(drawableSize: SIMD2(1600, 1000),
                                                              previewResolution: .auto,
                                                              denoise: true,
                                                              previewScale: scale),
                                      at: t)
            _ = bench.camera(camera, at: t)
            if step == 7 || step == 19 {
                bench.recordGPUTime(milliseconds: 99, sampleMilliseconds: 90, denoisePresentMilliseconds: 9)
                bench.recordPresented(at: t)
            }
            step += 1
            t += 0.3
        }
        // Once maxWarmUp is reached, measurement begins despite ongoing oscillation.
        _ = bench.camera(camera, at: OrbitBenchmark.maxWarmUp)
        bench.recordGPUTime(milliseconds: 14.0, sampleMilliseconds: 12.0, denoisePresentMilliseconds: 2.0)
        _ = bench.camera(camera, at: OrbitBenchmark.maxWarmUp + 1.0)
        #expect(bench.isFinished)
        #expect(bench.lastResultLine?.contains("GPU 14.0 ms (sample 12.0 ms, denoise+present 2.0 ms) | 0 frames") == true)
    }

    @Test func writesFormattedLineAndInvokesAutoQuitOnlyWhenEnabled() async throws {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "foldscape-bench-out-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: url) }

        let noQuit = OrbitBenchmark(seconds: 1, label: "Default (Full/Raw)", autoQuit: false, resultsURL: url)
        var noQuitCalled = false
        noQuit.onFinish = { noQuitCalled = true }
        let camera = OrbitCamera()
        _ = noQuit.camera(camera, at: 0)
        noQuit.recordFrameMetadata(OrbitBenchmark.Metadata(drawableSize: SIMD2(2880, 1860),
                                                           previewResolution: .full,
                                                           denoise: false,
                                                           previewScale: 1.0),
                                   at: 0)
        _ = noQuit.camera(camera, at: OrbitBenchmark.warmUp)
        noQuit.recordPresented(at: 2.0)
        noQuit.recordPresented(at: 2.05)
        noQuit.recordPresented(at: 2.10)
        noQuit.recordGPUTime(milliseconds: 24.5, sampleMilliseconds: 23.8, denoisePresentMilliseconds: 0.7)
        _ = noQuit.camera(camera, at: OrbitBenchmark.warmUp + 1.0)

        let written = try String(contentsOf: url, encoding: .utf8)
        #expect(written.contains("Default (Full/Raw) | drawable=2880x1860 | preview=full | denoise=off | scale=1.00 (changes 0)"))
        #expect(written.contains("20.0 fps"))
        #expect(written.contains("p95 50.0 ms"))
        #expect(written.contains("GPU 24.5 ms (sample 23.8 ms, denoise+present 0.7 ms) | 3 frames"))
        #expect(noQuitCalled == false)

        let autoQuitBench = OrbitBenchmark(seconds: 1, label: "quit-check", autoQuit: true, resultsURL: url)
        await withCheckedContinuation { continuation in
            autoQuitBench.onFinish = { continuation.resume() }
            _ = autoQuitBench.camera(camera, at: 0)
            _ = autoQuitBench.camera(camera, at: OrbitBenchmark.warmUp)
            _ = autoQuitBench.camera(camera, at: OrbitBenchmark.warmUp + 1.0)
        }
        #expect(autoQuitBench.isFinished)
    }

    @Test func benchmarkLaunchIsolatesDefaultsAndAppliesOverrides() throws {
        let userPresetsDir = FileManager.default.temporaryDirectory
            .appending(path: "foldscape-bench-presets-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: userPresetsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: userPresetsDir) }

        let standardDefaults = UserDefaults.ephemeral()
        standardDefaults.set(PreviewResolution.p360.rawValue, forKey: "previewResolution")

        let state = AppState.forLaunch(
            controlSocketPath: nil,
            presetLibrary: PresetLibrary(builtInFolder: PresetLibrary.standard.builtInFolder,
                                         userFolder: userPresetsDir),
            standardDefaults: standardDefaults,
            environment: [
                "FOLDSCAPE_ORBIT_BENCHMARK": "8",
                "FOLDSCAPE_BENCHMARK_PRESET": "gossamer cage",
                "FOLDSCAPE_BENCHMARK_PREVIEW": "full",
                "FOLDSCAPE_BENCHMARK_DENOISE": "off",
            ]
        )
        defer { state.cleanupEphemeralDefaults() }

        #expect(state.viewport.previewResolution == .full)
        #expect(state.viewport.denoise == false)
        #expect(state.recordsRecentFiles == false)
        #expect(standardDefaults.string(forKey: "previewResolution") == PreviewResolution.p360.rawValue)
        let gossamer = try #require(state.studio.builtInPresets.first { $0.name == "Gossamer Cage" })
        #expect(state.scene == gossamer.scene)
    }
}
