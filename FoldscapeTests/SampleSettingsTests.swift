import Foundation
import Testing
@testable import Foldscape

/// Sample defaults, menu caps, persistence, and "draft" thresholds across the viewport, final
/// image render, and video render pickers.
@Suite(.tags(.model))
@MainActor
struct SampleSettingsTests {
    @Test func defaultsAreChoices() {
        #expect(ViewportState.sampleTargetChoices.contains(AppState.forTests().viewport.sampleTarget))
        #expect(AppState.forTests().viewport.sampleTarget == 32)
        #expect(ViewportState.sampleTargetChoices == [16, 32, 64, 128, 256, 512, 1024])
        #expect(FinalRenderSettings.sampleChoices.contains(FinalRenderSettings().samples))
        #expect(FinalRenderSettings().samples == 128)
        #expect(FinalRenderSettings.sampleChoices == [32, 64, 128, 256, 512, 1024, 2048])
        #expect(VideoRenderSettings.sampleChoices.contains(VideoRenderSettings().samples))
        #expect(VideoRenderSettings().samples == 32)
        #expect(VideoRenderSettings.sampleChoices == [8, 12, 16, 32, 64, 128, 256, 512])
    }

    /// The viewport's chosen sample target persists across launches, while out-of-menu values
    /// (such as an older 16384 preference or a one-off `--control` count) do not corrupt it.
    @Test func viewportSampleTargetPersistsAcrossLaunchesAndIgnoresInvalidValues() {
        let defaults = UserDefaults.ephemeral()
        let first = AppState.forTests(userDefaults: defaults)
        #expect(first.viewport.sampleTarget == 32)

        first.viewport.sampleTarget = 128
        let relaunched = AppState.forTests(userDefaults: defaults)
        #expect(relaunched.viewport.sampleTarget == 128)

        // Setting an off-menu count (e.g. via `--control`) applies in-memory without overwriting the saved choice.
        relaunched.viewport.sampleTarget = 42
        #expect(relaunched.viewport.sampleTarget == 42)
        #expect(AppState.forTests(userDefaults: defaults).viewport.sampleTarget == 128)

        // A stale preference outside the current menu (e.g. 16384 from an older build) falls back.
        defaults.set(16384, forKey: "sampleTarget")
        #expect(AppState.forTests(userDefaults: defaults).viewport.sampleTarget == 32)
    }

    /// Final renders below 128 differ from the window, which is still partly denoised there.
    @Test func finalRenderDraftIsWhereTheWindowStopsDenoising() {
        #expect(ViewportRenderer.denoisedWeight(samples: FinalRenderSettings.windowRawFromSamples) == 0)
        #expect(ViewportRenderer.denoisedWeight(samples: FinalRenderSettings.windowRawFromSamples - 1) > 0)
        var settings = FinalRenderSettings()
        settings.samples = 64
        #expect(settings.isDraft)
        settings.samples = 128
        #expect(settings.isDraft == false)
    }

    @Test func videoDraftIsBelow32OrHalfSize() {
        var settings = VideoRenderSettings()
        #expect(settings.isDraft == false)  // the default, 32
        settings.samples = 16
        #expect(settings.isDraft)
        settings.samples = 256
        settings.halfSize = true
        #expect(settings.isDraft)
    }
}
