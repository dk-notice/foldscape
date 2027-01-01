import Foundation
import simd

nonisolated extension ToneCurve {
    /// The shader's name for the model's choice.
    nonisolated init(_ toneMap: Post.ToneMap) {
        switch toneMap {
        case .aces: self = .ACES
        case .agx: self = .agX
        case .filmic: self = .filmic
        case .uchimura: self = .uchimura
        }
    }
}

nonisolated extension PresentUniforms {
    /// The present pass's settings: how to average the accumulation (and blend the denoised
    /// image), then the post stack's settings as the GPU wants them, and the screen's HDR
    /// headroom (1 for an ordinary screen or an offscreen render). `height` is the output's,
    /// for the grain's size. `focusRatio` is `Lens.focus` for depth-coupled chromatic aberration.
    nonisolated init(sampleCount: Int, debugView: DebugView, denoisedWeight: Float, denoisedSampleCount: Int,
                     post: Post, headroom: Float, output: PresentOutput, height: Int, focusRatio: Float = 1,
                     highlight: BandHighlight? = nil) {
        func tuple(_ c: ToneCurveSpline.Channel) -> (Float, Float, Float, Float, Float) {
            (Float(c.blacks), Float(c.shadows), Float(c.midtones), Float(c.highlights), Float(c.whites))
        }
        self.init(sampleCount: UInt32(clamping: max(sampleCount, 1)), debugView: debugView,
                  denoisedWeight: denoisedWeight,
                  denoisedSampleCount: UInt32(clamping: max(denoisedSampleCount, 1)),
                  exposureScale: Float(post.exposureScale),
                  toneCurve: ToneCurve(post.toneMap),
                  vignette: Float(post.vignette),
                  grain: Float(post.grain),
                  chromaticAberration: Float(post.chromaticAberration),
                  lift: simd_float3(post.grade.lift),
                  gain: simd_float3(post.grade.gain),
                  inverseGamma: simd_float3(1 / post.grade.gamma),
                  headroom: max(headroom, 1),
                  output: output,
                  grainSize: max(Float(height) / Float(GrainReferenceHeight), 1),
                  bloom: Float(post.bloom),
                  bloomThreshold: Float(post.bloomThreshold),
                  bloomRadius: Float(post.bloomRadius),
                  depthAberration: Float(post.depthAberration),
                  focusRatio: max(focusRatio, 1e-3),
                  lensDistortion: Float(post.lensDistortion),
                  hasCurve: post.curve.isIdentity ? 0 : 1,
                  curveAll: tuple(post.curve.all),
                  curveRed: tuple(post.curve.red),
                  curveGreen: tuple(post.curve.green),
                  curveBlue: tuple(post.curve.blue),
                  bandHighlight: highlight == nil ? 0 : 1,
                  gradientClamp: highlight?.isClamped == true ? 1 : 0,
                  gradientMin: highlight?.minimum ?? 0,
                  gradientMax: highlight?.maximum ?? 1,
                  gradientRepeat: highlight?.repeats ?? 1,
                  gradientOffset: highlight?.offset ?? 0)
    }
}
