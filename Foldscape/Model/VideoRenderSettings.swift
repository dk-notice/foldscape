import Foundation
import UniformTypeIdentifiers

/// How a video is rendered from the timeline (step 14): picture size, frame rate, samples,
/// which stretch of the timeline, and the format. A choice for the render, not part of the
/// scene: not saved with it, not undone. The dialog remembers it while the app runs.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct VideoRenderSettings: Equatable {
    var size = FinalRenderSettings.Size.fixed(width: 1920, height: 1080, name: "HD")
    /// Used when `size` is `.custom`.
    var customWidth = 1920
    var customHeight = 1080
    /// Draft: half the width and height, a quarter of the time.
    var halfSize = false
    var frameRate = 30
    /// 32: at 60 fps the grain changes every frame and mostly averages out (step 15's clips).
    var samples = 32
    /// Stop shooting samples on converged backdrop and flat areas while keeping full samples on
    /// noisy crevices, metals, and DOF edges (step 62).
    var adaptiveSampling = true
    var format = Format.png
    /// Movies: keep the PNG frames after the movie is saved (otherwise they're removed).
    var keepFrames = false
    /// The stretch of the timeline to render, in seconds. `end` nil means to the timeline's end,
    /// so a longer timeline is still rendered whole.
    var start = 0.0
    var end: Double?

    static let sizeChoices: [FinalRenderSettings.Size] = [
        .window(scale: 1), .window(scale: 2),
        .fixed(width: 1280, height: 720, name: "720p"),
        .fixed(width: 1920, height: 1080, name: "HD"),
        .fixed(width: 3840, height: 2160, name: "4K"),
        .custom,
    ]
    static let frameRateChoices = [24, 25, 30, 60]
    /// 8, 12 and 16 are drafts (`isDraft`): grainy, but enough to judge the motion.
    static let sampleChoices = [8, 12, 16, 32, 64, 128, 256, 512]

    /// A quick look at the motion before a long render: few samples or half size.
    var isDraft: Bool { samples < 32 || halfSize }
    /// True when adaptive sampling is enabled and the target exceeds the minimum check count.
    var usesAdaptiveSampling: Bool { adaptiveSampling && samples > FinalRenderSettings.adaptiveMinSamples }

    /// What the video is saved as: a PNG sequence (14a), or a movie made from PNG frames at
    /// the end (14b; the frames are the safe copy, so movie renders resume the same way).
    enum Format: String, CaseIterable {
        case png
        case png16
        case h264
        /// 10-bit only: no banding in smooth gradients, the same size as 8-bit (owner chose 2026-11-30).
        case hevc10
        case prores

        var name: String {
            switch self {
            case .png: "PNG sequence"
            case .png16: "PNG 16-bit sequence"
            case .h264: "H.264 movie"
            case .hevc10: "HEVC 10-bit movie"
            case .prores: "ProRes 422 HQ movie"
            }
        }

        var isMovie: Bool { self != .png && self != .png16 }

        /// MPEG-4 ("mp4") plays anywhere; ProRes, an editing format, goes in a QuickTime "mov".
        var movieContentType: UTType { self == .prores ? .quickTimeMovie : .mpeg4Movie }
        var movieExtension: String { movieContentType.preferredFilenameExtension ?? "mp4" }

        /// The frames rendered for this format: 8-bit for PNG and H.264, 16-bit for PNG 16-bit
        /// and the movies that keep more than 8 bits (HEVC 10-bit, ProRes).
        var frameFormat: FinalRenderSettings.Format {
            switch self {
            case .png, .h264: .png
            case .png16, .hevc10, .prores: .png16
            }
        }

        /// Disk space per pixel a frame may take: uncompressed RGB, which a PNG of a detailed,
        /// slightly noisy picture comes close to.
        var bytesPerPixelOnDisk: Int { frameFormat == .png ? 3 : 6 }

        /// The longest side the movie's encoder takes (measured, step 14b: H.264 refuses
        /// 4112 wide; HEVC took 8704 but 8192 is its standard's 8K). Checked in the dialog, so a
        /// long render never ends in a movie that can't be written.
        var movieMaxSide: Int? {
            switch self {
            case .h264: 4096
            case .hevc10: 8192
            case .png, .png16, .prores: nil
            }
        }

        /// A movie's bytes per pixel per frame, for the estimate: measured on the fly-around
        /// clip at 128 samples (step 14b). Grainy drafts below 128 samples take about twice that.
        func movieBytesPerPixel(samples: Int) -> Double {
            let draft = samples < 128 ? 2.0 : 1.0
            switch self {
            case .png, .png16: return 0
            case .h264, .hevc10: return 0.18 * draft
            case .prores: return 1.1  // nearly constant: ProRes doesn't follow the picture much
            }
        }
    }

    /// The frame's size in pixels, given the window's picture size. Even on both sides, which
    /// video encoders need (so PNG frames can become a movie later).
    func pixelSize(window: SIMD2<Int>) -> SIMD2<Int> {
        var pixels = FinalRenderSettings.pixelSize(size, custom: SIMD2(customWidth, customHeight), window: window)
        if halfSize { pixels = pixels / 2 }
        return SIMD2(max(pixels.x / 2 * 2, 16), max(pixels.y / 2 * 2, 16))
    }

    /// The frames to render for a timeline `length` seconds long.
    func frames(length: Double) -> VideoFrames {
        VideoFrames(frameRate: frameRate, length: length, start: start, end: end ?? length)
    }
}

/// Which frames make up a video and when each one is. Frame `n` shows the timeline at
/// `n ÷ frameRate` seconds, so an 8-second timeline at 30 frames a second has frames 0…239,
/// the last 1/30 s before the end: a looping clip doesn't show its first picture twice.
/// Frame numbers count from the timeline's start even when rendering only part of it, so a
/// re-rendered stretch slots in among the frames already there.
nonisolated struct VideoFrames: Equatable {
    let frameRate: Int
    /// The frame numbers to render, in order.
    let range: Range<Int>

    init(frameRate: Int, length: Double, start: Double, end: Double) {
        self.frameRate = max(frameRate, 1)
        let rate = Double(self.frameRate)
        let all = max(Int((length * rate).rounded()), 1)
        let first = Int((start * rate).rounded()).clamped(to: 0...(all - 1))
        let last = Int((end * rate).rounded()).clamped(to: (first + 1)...all)
        range = first..<last
    }

    var count: Int { range.count }

    /// The time on the timeline that frame `frame` shows.
    func time(of frame: Int) -> Double { Double(frame) / Double(frameRate) }
}
