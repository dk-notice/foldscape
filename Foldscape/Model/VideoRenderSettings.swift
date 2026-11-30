import Foundation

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
    var samples = 256
    var format = Format.png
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
    /// Below 128 for drafts: grainy, but enough to judge the motion. 128 and up match the
    /// window's raw picture, as final renders do.
    static let sampleChoices = [16, 32, 64, 128, 256, 512, 1024, 2048, 4096]

    /// Picture formats a frame can be saved in. 14b adds movie files.
    enum Format: String, CaseIterable {
        case png
        case png16

        var name: String {
            switch self {
            case .png: "PNG sequence"
            case .png16: "PNG 16-bit sequence"
            }
        }

        /// How each frame is written.
        var frameFormat: FinalRenderSettings.Format {
            switch self {
            case .png: .png
            case .png16: .png16
            }
        }

        /// Disk space per pixel a frame may take: uncompressed RGB, which a PNG of a detailed,
        /// slightly noisy picture comes close to.
        var bytesPerPixelOnDisk: Int {
            switch self {
            case .png: 3
            case .png16: 6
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
