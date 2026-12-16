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
    /// headroom (1 for an ordinary screen or an offscreen render). `height` is the output's,
    /// for the grain's size.
    nonisolated init(sampleCount: Int, debugView: DebugView, denoisedWeight: Float, denoisedSampleCount: Int,
                     post: Post, headroom: Float, output: PresentOutput, height: Int,
                     glowJitterOffset: SIMD2<Float> = .zero) {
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
                  glowLight: post.glow.isShown ? simd_float3(post.glow.colour * post.glow.strength) : .zero,
                  glowJitterOffset: glowJitterOffset)
    }
}
