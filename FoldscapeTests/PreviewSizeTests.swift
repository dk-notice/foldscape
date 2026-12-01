import Testing
@testable import Foldscape

struct PreviewSizeTests {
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
}
