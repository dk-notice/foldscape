import Testing
@testable import Foldscape

/// Step 16's sample numbers (chosen from step 15's sheets): each default is one of its menu's
/// choices, and the "draft" notes switch at the right counts.
@MainActor
struct SampleSettingsTests {
    @Test func defaultsAreChoices() {
        #expect(AppState.sampleTargetChoices.contains(AppState.forTests().sampleTarget))
        #expect(AppState.forTests().sampleTarget == 256)
        #expect(FinalRenderSettings.sampleChoices.contains(FinalRenderSettings().samples))
        #expect(FinalRenderSettings().samples == 256)
        #expect(VideoRenderSettings.sampleChoices.contains(VideoRenderSettings().samples))
        #expect(VideoRenderSettings().samples == 32)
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
