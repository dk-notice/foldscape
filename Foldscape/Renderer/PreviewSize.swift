import Foundation

/// How small the moving preview is drawn: window pixels per preview pixel along each axis,
/// from `steps`. Half size (2) unless the preview's frames are too slow for 60 fps; then
/// smaller, down to a third (3, the most MetalFX enlarges). Heavy scenes and big windows get
/// a smaller, softer preview that keeps up; everything else looks as before.
///
/// It watches the GPU time of preview frames: after `framesToJudge` frames at one size it
/// predicts each size's time (GPU time goes with the pixel count) and moves to the largest
/// that fits `budgetMilliseconds`. Growing again needs room to spare (`growMargin`), so it
/// doesn't flip between two sizes. Each change costs a new MetalFX denoiser (a few hundredths
/// of a second, and its memory of earlier frames), so a few fixed steps, not a smooth size.
///
/// Why 60 fps: at the 120 Hz cap a frame that misses a refresh waits for the next one, so
/// 9–16 ms frames all show at 60 fps, 17–25 ms at 40 (step 18a). Smaller than needed for
/// 60 would only blur the picture for nothing until 120 is reached.
nonisolated struct PreviewSize: Equatable {
    static let steps: [Double] = [2, 2.25, 2.5, 2.75, 3]
    /// GPU time a preview frame may take: 16.7 ms per two refreshes, less the time to
    /// encode the frame and get it to the screen.
    static let budgetMilliseconds = 13.0
    static let growMargin = 0.8
    static let framesToJudge = 8

    private(set) var stepIndex = 0
    private var milliseconds: [Double] = []

    var scale: Double { Self.steps[stepIndex] }

    /// The preview image's size for a window of `width` × `height` pixels. Rounded up, so the
    /// enlargement never exceeds the step (MetalFX refuses more than 3×).
    func pixelSize(width: Int, height: Int) -> (width: Int, height: Int) {
        (max(Int((Double(width) / scale).rounded(.up)), 1), max(Int((Double(height) / scale).rounded(.up)), 1))
    }

    /// One preview frame's GPU time, drawn at `scale`. Frames drawn before the last change
    /// are ignored. Returns true if the size changed.
    @discardableResult
    mutating func record(milliseconds time: Double, scale drawnScale: Double) -> Bool {
        guard drawnScale == scale else { return false }
        milliseconds.append(time)
        guard milliseconds.count >= Self.framesToJudge else { return false }
        let median = milliseconds.sorted()[milliseconds.count / 2]
        milliseconds.removeAll()
        func predicted(_ index: Int) -> Double {
            let ratio = scale / Self.steps[index]
            return median * ratio * ratio
        }
        let fits = Self.steps.indices.first { predicted($0) <= Self.budgetMilliseconds } ?? Self.steps.count - 1
        let fitsWithRoom = Self.steps.indices.first { predicted($0) <= Self.budgetMilliseconds * Self.growMargin }
            ?? Self.steps.count - 1
        let next = fits > stepIndex ? fits : min(fitsWithRoom, stepIndex)
        guard next != stepIndex else { return false }
        stepIndex = next
        return true
    }
}
