import Foundation

/// Moving-preview resolution mode. `auto` uses adaptive stepping (`50% → 33%`) targeting the
/// chosen frame-rate floor; `full` keeps native 100% viewport resolution while moving; fixed
/// presets (`720p`–`180p`) lock the moving preview height to that vertical pixel count (clamped
/// to the viewport height, preserving aspect ratio) for faster orbiting on heavy scenes. Viewing
/// choice: remembered in preferences, never saved in files.
nonisolated enum PreviewResolution: String, CaseIterable, Equatable, Sendable {
    case auto
    case full
    case p720 = "720p"
    case p540 = "540p"
    case p360 = "360p"
    case p180 = "180p"

    var name: String {
        switch self {
        case .auto: "Auto"
        case .full: "Full"
        case .p720: "720p"
        case .p540: "540p"
        case .p360: "360p"
        case .p180: "180p"
        }
    }

    var fixedHeight: Int? {
        switch self {
        case .auto, .full: nil
        case .p720: 720
        case .p540: 540
        case .p360: 360
        case .p180: 180
        }
    }

    init(remembered rawValue: String?) {
        self = rawValue.flatMap(Self.init(rawValue:)) ?? .auto
    }
}

/// Adaptive preview frame-rate floor used when `PreviewResolution` is `.auto`. Sets the per-frame
/// time budget before `PreviewSize` shrinks toward 33%.
nonisolated enum PreviewFrameRateFloor: Int, CaseIterable, Equatable, Sendable {
    case fps30 = 30
    case fps60 = 60
    case fps120 = 120

    var name: String { "\(rawValue) fps" }

    /// Frame budget in milliseconds (leaving a small margin below `1000 / fps` for frame-to-frame
    /// jitter on 60/120 Hz displays).
    var budgetMilliseconds: Double {
        switch self {
        case .fps30: 30.0
        case .fps60: PreviewSize.budgetMilliseconds
        case .fps120: 7.5
        }
    }

    init(remembered rawValue: Int?) {
        self = rawValue.flatMap(Self.init(rawValue:)) ?? .fps60
    }
}

/// How small the moving preview is drawn: window pixels per preview pixel along each axis,
/// from `steps`. Half size (2) unless the preview's frames are too slow for the target frame-rate
/// floor; then smaller, down to a third (3, the most MetalFX enlarges). Heavy scenes and big
/// windows get a smaller, softer preview that keeps up; everything else looks as before.
///
/// It watches how long preview frames take, from the start of `draw` until the GPU is done:
/// after `framesToJudge` frames at one size it predicts each size's time (the GPU's part goes
/// with the pixel count, the CPU's doesn't) and moves to the largest that fits
/// `budgetMilliseconds`. Growing again needs room to spare (`growMargin`), so it
/// doesn't flip between two sizes. Each change costs a new MetalFX denoiser (a few hundredths
/// of a second, and its memory of earlier frames), so a few fixed steps, not a smooth size.
///
/// Why 60 fps by default: at the 120 Hz cap a frame that misses a refresh waits for the next one,
/// so 9–16 ms frames all show at 60 fps, 17–25 ms at 40 (step 18a). Smaller than needed for
/// 60 would only blur the picture for nothing until 120 is reached.
nonisolated struct PreviewSize {
    static let steps: [Double] = [2, 2.25, 2.5, 2.75, 3]
    /// Default time a preview frame may take, CPU and GPU: two 120 Hz refreshes (16.7 ms) less
    /// room for frames that take a little longer than usual, so few miss the second refresh.
    static let budgetMilliseconds = 15.0
    static let growMargin = 0.8
    static let framesToJudge = 8
    /// MetalFX temporal denoised scaler enlarges at most 3× along each axis.
    static let maxDenoiserUpscale = 3

    private var stepIndex = 0
    private var gpuMilliseconds: [Double] = []
    private var otherMilliseconds: [Double] = []

    var scale: Double { Self.steps[stepIndex] }

    /// The preview image's size for a window of `width` × `height` pixels in adaptive Auto mode.
    /// Rounded up, so the enlargement never exceeds the step (MetalFX refuses more than 3×).
    func pixelSize(width: Int, height: Int) -> (width: Int, height: Int) {
        (max(Int((Double(width) / scale).rounded(.up)), 1), max(Int((Double(height) / scale).rounded(.up)), 1))
    }

    /// The preview image's size for `resolution`: adaptive `Auto`, native `Full`, or a fixed
    /// vertical pixel preset (`720p`–`180p`, clamped to the viewport's native height and preserving
    /// aspect ratio).
    func pixelSize(width: Int, height: Int, resolution: PreviewResolution) -> (width: Int, height: Int) {
        if resolution == .full {
            return (max(width, 1), max(height, 1))
        }
        guard let targetHeight = resolution.fixedHeight else {
            return pixelSize(width: width, height: height)
        }
        let safeWidth = max(width, 1), safeHeight = max(height, 1)
        let previewHeight = max(min(targetHeight, safeHeight), 1)
        let previewWidth = min(max(Int((Double(safeWidth) * Double(previewHeight) / Double(safeHeight)).rounded()), 1),
                               safeWidth)
        return (previewWidth, previewHeight)
    }

    /// Output size handed to MetalFX for a preview of `inputWidth` × `inputHeight` on a viewport of
    /// `viewportWidth` × `viewportHeight`. Capped at 3× along each axis so low fixed presets
    /// (`180p`–`540p`) still denoise cleanly via MetalFX while `Present.metal` stretches the rest.
    static func denoiserOutputSize(inputWidth: Int, inputHeight: Int,
                                   viewportWidth: Int, viewportHeight: Int) -> (width: Int, height: Int) {
        (min(max(viewportWidth, 1), max(inputWidth, 1) * maxDenoiserUpscale),
         min(max(viewportHeight, 1), max(inputHeight, 1) * maxDenoiserUpscale))
    }

    /// Clears partial frame-time samples when the preview mode or frame-rate floor changes so
    /// frames measured under an earlier setting cannot immediately trigger a step change.
    mutating func clearSamples() {
        gpuMilliseconds.removeAll()
        otherMilliseconds.removeAll()
    }

    /// One preview frame drawn at `scale`: its whole time and the GPU's part of it. Frames drawn
    /// before the last change are ignored.
    mutating func record(frameMilliseconds: Double, gpuMilliseconds gpu: Double, scale drawnScale: Double,
                         budgetMilliseconds budget: Double = Self.budgetMilliseconds) {
        guard drawnScale == scale else { return }
        gpuMilliseconds.append(gpu)
        otherMilliseconds.append(max(frameMilliseconds - gpu, 0))
        guard gpuMilliseconds.count >= Self.framesToJudge else { return }
        func median(_ values: [Double]) -> Double { values.sorted()[values.count / 2] }
        let gpuMedian = median(gpuMilliseconds), otherMedian = median(otherMilliseconds)
        gpuMilliseconds.removeAll()
        otherMilliseconds.removeAll()
        func predicted(_ index: Int) -> Double {
            let ratio = scale / Self.steps[index]
            return otherMedian + gpuMedian * ratio * ratio
        }
        let fits = Self.steps.indices.first { predicted($0) <= budget } ?? Self.steps.count - 1
        let fitsWithRoom = Self.steps.indices.first { predicted($0) <= budget * Self.growMargin }
            ?? Self.steps.count - 1
        stepIndex = fits > stepIndex ? fits : min(fitsWithRoom, stepIndex)
    }
}
