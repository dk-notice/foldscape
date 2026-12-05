import Foundation

/// How long a final render or a video will take, worked out from a short trial render
/// (`ExportTrial`): the trial gives the GPU's seconds per pixel per sample for these very
/// scenes, and the rest is arithmetic. Saving and movie making aren't trialled; they cost
/// measured constants per megapixel (export timing a, M4 Max, HD frames of the default scene).
///
/// Why a trial and not the window's own timing (as before): a video's frames can differ ten
/// times in cost along a clip that flies in, and the window's time included its denoiser below
/// 128 samples while ignoring the export's own overheads: the old guess was measured at 0.67 ×
/// the real time for stills and 0.37 × for a clip flying in.
nonisolated enum ExportEstimate {
    /// How many frames of a video the trial renders, spread from its first frame to its last.
    static let trialFrameCount = 8

    /// Seconds to save one picture per megapixel: an 8-bit PNG about 0.03 (0.06 for HD),
    /// 16-bit PNG, HEIC and EXR about 0.07 (0.13–0.14 for HD).
    static func saveSecondsPerMegapixel(sixteenBit: Bool) -> Double { sixteenBit ? 0.07 : 0.03 }

    /// Seconds to put one frame into a movie per megapixel: H.264 0.011, HEVC 0.017, ProRes
    /// 0.019 (30 HD frames each); the largest is used for all three.
    static let movieSecondsPerMegapixel = 0.02

    /// The frames a video's trial renders: up to `trialFrameCount`, evenly spread, always
    /// including the first and the last.
    static func trialFrames(_ range: Range<Int>) -> [Int] {
        guard range.count > trialFrameCount else { return Array(range) }
        let span = Double(range.count - 1)
        return (0..<trialFrameCount).map { range.lowerBound + Int((span * Double($0) / Double(trialFrameCount - 1)).rounded()) }
    }

    /// Seconds for `frames` pictures of `pixels` at `samples`, each saved, then made into a
    /// movie if `movie`. `secondsPerPixelSample` is the trial's average over its scenes.
    ///
    /// A video writes up to `savesAtOnce` frames while the next renders (export timing b), so
    /// after the first frame each costs its render or its share of the saves, whichever is
    /// longer, and only the last save adds its whole time. A still (one frame) is render + save.
    static func seconds(secondsPerPixelSample: Double, pixels: SIMD2<Int>, samples: Int, frames: Int = 1,
                        sixteenBit: Bool, movie: Bool = false, savesAtOnce: Int = 1) -> Double {
        let pixelCount = Double(pixels.x) * Double(pixels.y)
        let megapixels = pixelCount / 1_000_000
        let render = secondsPerPixelSample * pixelCount * Double(samples)
        let save = saveSecondsPerMegapixel(sixteenBit: sixteenBit) * megapixels
        let encode = movie ? movieSecondsPerMegapixel * megapixels : 0
        guard frames > 0 else { return 0 }
        let perLaterFrame = max(render, save / Double(max(savesAtOnce, 1)))
        return render + save + Double(frames - 1) * perLaterFrame + Double(frames) * encode
    }
}
