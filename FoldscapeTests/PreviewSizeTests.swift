import Testing
@testable import Foldscape

@Suite(.tags(.model))
nonisolated struct PreviewSizeTests {
    /// Records `frames` frames at the current scale: `gpu` ms on the GPU plus `other` ms of CPU.
    private func feed(_ size: inout PreviewSize, gpu: Double, other: Double = 1,
                      frames: Int = PreviewSize.framesToJudge) {
        for _ in 0..<frames {
            size.record(frameMilliseconds: gpu + other, gpuMilliseconds: gpu, scale: size.scale)
        }
    }

    @Test func fastFramesStayAtHalfSize() {
        var size = PreviewSize()
        feed(&size, gpu: 6)
        #expect(size.scale == 2)
    }

    @Test func slowFramesShrinkJustEnough() {
        var size = PreviewSize()
        feed(&size, gpu: 19)  // 18a's full-screen default scene: 1 + 19 × (2 / 2.5)² ≈ 13.2 ms fits
        #expect(size.scale == 2.5)
    }

    @Test func cpuTimeDoesNotShrinkWithThePicture() {
        var size = PreviewSize()
        feed(&size, gpu: 19, other: 3)  // 3 + 12.2 at 2.5 doesn't fit; 3 + 10.0 at 2.75 does
        #expect(size.scale == 2.75)
    }

    @Test func neverSmallerThanAThird() {
        var size = PreviewSize()
        feed(&size, gpu: 80)
        #expect(size.scale == 3)
    }

    @Test func waitsForEnoughFrames() {
        var size = PreviewSize()
        feed(&size, gpu: 30, frames: PreviewSize.framesToJudge - 1)
        #expect(size.scale == 2)
    }

    @Test func framesFromBeforeAChangeAreIgnored() {
        var size = PreviewSize()
        feed(&size, gpu: 19)
        for _ in 0..<20 { size.record(frameMilliseconds: 2, gpuMilliseconds: 1, scale: 2) }
        #expect(size.scale == 2.5)
    }

    @Test func growsBackOnlyWithRoomToSpare() {
        var size = PreviewSize()
        feed(&size, gpu: 19)
        #expect(size.scale == 2.5)
        // Within budget at 2.25 (1 + 12.1 ms), but not with room to spare: stays.
        feed(&size, gpu: 9.8)
        #expect(size.scale == 2.5)
        // A lighter scene: back to half size.
        feed(&size, gpu: 5)
        #expect(size.scale == 2)
    }

    @Test func enlargementNeverExceedsTheStep() {
        var size = PreviewSize()
        feed(&size, gpu: 80)
        let (width, height) = size.pixelSize(width: 3401, height: 2201)
        #expect(Double(3401) / Double(width) <= 3)
        #expect(Double(2201) / Double(height) <= 3)
    }

    @Test func fixedPreviewResolutionScalesAspectAndCapsDenoiserUpscaleAt3x() {
        let size = PreviewSize()
        // 16:10 Retina viewport (2400 × 1500) at 360p -> 576 × 360; MetalFX output caps at 3× (1728 × 1080).
        let p360 = size.pixelSize(width: 2400, height: 1500, resolution: .p360)
        #expect(p360.height == 360)
        #expect(p360.width == 576)
        let denoised360 = PreviewSize.denoiserOutputSize(inputWidth: p360.width, inputHeight: p360.height,
                                                         viewportWidth: 2400, viewportHeight: 1500)
        #expect(denoised360.width == p360.width * 3)
        #expect(denoised360.height == p360.height * 3)

        // Small viewport shorter than 720p clamps to native height instead of upsampling.
        let small720 = size.pixelSize(width: 800, height: 500, resolution: .p720)
        #expect(small720.width == 800 && small720.height == 500)

        // Full mode stays at 100% native viewport resolution for both rendering and MetalFX.
        let full = size.pixelSize(width: 3400, height: 2200, resolution: .full)
        #expect(full.width == 3400 && full.height == 2200)
        let denoisedFull = PreviewSize.denoiserOutputSize(inputWidth: full.width, inputHeight: full.height,
                                                          viewportWidth: 3400, viewportHeight: 2200)
        #expect(denoisedFull.width == 3400 && denoisedFull.height == 2200)

        // Auto mode stays full viewport output size for MetalFX (within its 3× ceiling).
        let auto = size.pixelSize(width: 2400, height: 1500, resolution: .auto)
        let denoisedAuto = PreviewSize.denoiserOutputSize(inputWidth: auto.width, inputHeight: auto.height,
                                                          viewportWidth: 2400, viewportHeight: 1500)
        #expect(denoisedAuto.width == 2400 && denoisedAuto.height == 1500)
    }

    @Test func frameRateFloorBudgetControlsWhenAutoPreviewShrinks() {
        // Under a 19 ms GPU frame + 1 ms CPU (20 ms total): 30 fps floor stays at half size (2),
        // while 60 fps floor shrinks to 2.5.
        var floor30 = PreviewSize()
        for _ in 0..<PreviewSize.framesToJudge {
            floor30.record(frameMilliseconds: 20, gpuMilliseconds: 19, scale: floor30.scale,
                           budgetMilliseconds: PreviewFrameRateFloor.fps30.budgetMilliseconds)
        }
        #expect(floor30.scale == 2)

        // Under a 10 ms GPU frame + 1 ms CPU (11 ms total): 60 fps stays at 2, 120 fps shrinks.
        var floor120 = PreviewSize()
        for _ in 0..<PreviewSize.framesToJudge {
            floor120.record(frameMilliseconds: 11, gpuMilliseconds: 10, scale: floor120.scale,
                            budgetMilliseconds: PreviewFrameRateFloor.fps120.budgetMilliseconds)
        }
        #expect(floor120.scale > 2)
    }
}
