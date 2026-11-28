import Foundation
import simd

extension ToneCurve {
    /// The shader's name for the model's choice.
    nonisolated init(_ toneMap: Post.ToneMap) {
        switch toneMap {
        case .aces: self = .ACES
        case .agx: self = .agX
        case .filmic: self = .filmic
        case .reinhard: self = .reinhard
        case .none: self = .none
        }
    }
}

extension PresentUniforms {
    /// The present pass's settings: how to average the accumulation (and blend the denoised
    /// image), then the post stack's settings as the GPU wants them, and the screen's HDR
    /// headroom (1 for an ordinary screen or an offscreen render).
    nonisolated init(sampleCount: Int, debugView: DebugView, denoisedWeight: Float, denoisedSampleCount: Int,
                     post: Post, headroom: Float) {
        self.init(sampleCount: UInt32(clamping: max(sampleCount, 1)), debugView: debugView,
                  denoisedWeight: denoisedWeight,
                  denoisedSampleCount: UInt32(clamping: max(denoisedSampleCount, 1)),
                  exposureScale: Float(exp2(post.exposure)),
                  toneCurve: ToneCurve(post.toneMap),
                  vignette: Float(post.vignette),
                  grain: Float(post.grain),
                  chromaticAberration: Float(post.chromaticAberration),
                  lift: simd_float3(post.grade.lift),
                  gain: simd_float3(post.grade.gain),
                  inverseGamma: simd_float3(1 / post.grade.gamma),
                  headroom: max(headroom, 1))
    }
}
