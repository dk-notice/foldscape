import Foundation
import UniformTypeIdentifiers

/// How a final render is made: the picture's size, samples per pixel, and the file format.
/// A choice for the render, not part of the scene: not saved with it, not undone. The dialog
/// remembers it while the app runs.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct FinalRenderSettings: Equatable {
    var size = Size.window(scale: 1)
    /// Used when `size` is `.custom`.
    var customWidth = 3840
    var customHeight = 2160
    /// 128: clean raw still for standard scenes and the exact threshold where `isDraft` turns off.
    var samples = 128
    /// Stop shooting samples on converged backdrop and flat areas while keeping full samples on
    /// noisy crevices, metals, and DOF edges (step 62).
    var adaptiveSampling = true
    var format = Format.png

    enum Size: Hashable {
        /// The window's picture (in pixels) times this.
        case window(scale: Int)
        case fixed(width: Int, height: Int, name: String)
        case custom

        /// "Window × 2 (2880 × 1800)", "HD (1920 × 1080)", "Custom" (the video's sizes too).
        func name(window: SIMD2<Int>) -> String {
            switch self {
            case .window(let scale):
                let label = scale == 1 ? "Window size" : "Window × \(scale)"
                return "\(label) (\(window.x * scale) × \(window.y * scale))"
            case .fixed(let width, let height, let name): return "\(name) (\(width) × \(height))"
            case .custom: return "Custom"
            }
        }
    }

    static let sizeChoices: [Size] = [
        .window(scale: 1), .window(scale: 2), .window(scale: 3), .window(scale: 4),
        .fixed(width: 1920, height: 1080, name: "HD"),
        .fixed(width: 3840, height: 2160, name: "4K"),
        .fixed(width: 7680, height: 4320, name: "8K"),
        .custom,
    ]
    /// A final render is always raw (no denoiser: step 15 measured the denoised image worse
    /// than raw from ~32 samples). 32 and 64 are drafts (`isDraft`).
    static let sampleChoices = [32, 64, 128, 256, 512, 1024, 2048]
    /// Accepted sample counts for exact-size renders (up to the dialog's 2048 ceiling).
    static let sampleRange = 1...2048

    /// Below 128 the window's picture is still partly denoised, so it looks cleaner than this
    /// raw render will; from 128 the window shows the raw average and they match exactly.
    /// (128 is where `ViewportRenderer.denoisedWeight` reaches 0; a test keeps them together.)
    var isDraft: Bool { samples < Self.windowRawFromSamples }
    static let windowRawFromSamples = 128
    /// Minimum samples before the first adaptive convergence check (exact 4×4 Sobol prefix).
    static let adaptiveMinSamples = 16
    /// True when adaptive sampling is enabled and the target exceeds the minimum check count.
    var usesAdaptiveSampling: Bool { adaptiveSampling && samples > Self.adaptiveMinSamples }
    /// Either side, in pixels. 16384 is the largest texture Apple Silicon GPUs make.
    static let sideRange = 16...16384

    /// The picture's size in pixels, given the window's picture size in pixels.
    func pixelSize(window: SIMD2<Int>) -> SIMD2<Int> {
        Self.pixelSize(size, custom: SIMD2(customWidth, customHeight), window: window)
    }

    /// `size` in pixels (also used by video renders), never more than `sideRange` a side.
    static func pixelSize(_ size: Size, custom: SIMD2<Int>, window: SIMD2<Int>) -> SIMD2<Int> {
        let pixels: SIMD2<Int>
        switch size {
        case .window(let scale): pixels = window &* scale
        case .fixed(let width, let height, _): pixels = SIMD2(width, height)
        case .custom: pixels = custom
        }
        // Too big: shrink both sides alike, so the picture keeps its shape.
        let largest = Double(max(pixels.x, pixels.y)), limit = Double(sideRange.upperBound)
        let fitted = largest > limit
            ? SIMD2(Int(Double(pixels.x) * limit / largest), Int(Double(pixels.y) * limit / largest))
            : pixels
        return fitted.clamped(lowerBound: SIMD2(repeating: sideRange.lowerBound),
                              upperBound: SIMD2(repeating: sideRange.upperBound))
    }

    enum Format: String, CaseIterable {
        /// 8-bit PNG: the window's picture with HDR highlights off.
        case png
        /// The same picture in 16 bits per channel: no banding when edited heavily elsewhere.
        case png16
        /// HEIC with an HDR gain map: the 16-bit picture for ordinary screens, plus how much
        /// brighter each part is on an HDR screen, so Preview and Photos show the window's
        /// HDR highlights.
        case hdr
        /// OpenEXR, 16-bit float: the light before the tone curve (exposure, glow, vignette and
        /// chromatic aberration only), nothing clipped, for finishing in another app.
        case exr

        var name: String {
            switch self {
            case .png: "PNG"
            case .png16: "PNG 16-bit"
            case .hdr: "HDR (HEIC)"
            case .exr: "OpenEXR"
            }
        }

        var contentType: UTType {
            switch self {
            case .png, .png16: .png
            case .hdr: .heic
            case .exr: UTType("com.ilm.openexr-image") ?? .image
            }
        }

        /// Whether the scene goes inside the file; OpenEXR gets a scene file beside it instead.
        var carriesScene: Bool { self != .exr }

        /// GPU memory per pixel for the finished picture (on top of the 16-byte sum).
        var bytesPerPixel: Int {
            switch self {
            case .png: 4
            case .png16, .exr: 8
            case .hdr: 16  // the 16-bit picture and the HDR one
            }
        }
    }
}
