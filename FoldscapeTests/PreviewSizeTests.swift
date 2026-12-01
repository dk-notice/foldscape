import Testing
@testable import Foldscape

struct PreviewSizeTests {
    /// Records `frames` frames of `milliseconds` at the current scale.
    private func feed(_ size: inout PreviewSize, _ milliseconds: Double, frames: Int = PreviewSize.framesToJudge) {
        for _ in 0..<frames { size.record(milliseconds: milliseconds, scale: size.scale) }
    }

    @Test func fastFramesStayAtHalfSize() {
        var size = PreviewSize()
        feed(&size, 6)
        #expect(size.scale == 2)
    }

    @Test func slowFramesShrinkJustEnough() {
        var size = PreviewSize()
        feed(&size, 19)  // 18a's full-screen default scene: 19 × (2 / 2.5)² ≈ 12.2 ms fits
        #expect(size.scale == 2.5)
    }

    @Test func neverSmallerThanAThird() {
        var size = PreviewSize()
        feed(&size, 80)
        #expect(size.scale == 3)
    }

    @Test func waitsForEnoughFrames() {
        var size = PreviewSize()
        feed(&size, 30, frames: PreviewSize.framesToJudge - 1)
        #expect(size.scale == 2)
    }

    @Test func framesFromBeforeAChangeAreIgnored() {
        var size = PreviewSize()
        feed(&size, 19)
        for _ in 0..<20 { size.record(milliseconds: 1, scale: 2) }
        #expect(size.scale == 2.5)
    }

    @Test func growsBackOnlyWithRoomToSpare() {
        var size = PreviewSize()
        feed(&size, 19)
        #expect(size.scale == 2.5)
        // Just within budget at 2.25 (12.1 ms), but not with room to spare: stays.
        feed(&size, 9.8)
        #expect(size.scale == 2.5)
        // A lighter scene: back to half size.
        feed(&size, 5)
        #expect(size.scale == 2)
    }

    @Test func enlargementNeverExceedsTheStep() {
        var size = PreviewSize()
        feed(&size, 80)
        let (width, height) = size.pixelSize(width: 3401, height: 2201)
        #expect(Double(3401) / Double(width) <= 3)
        #expect(Double(2201) / Double(height) <= 3)
    }
}
