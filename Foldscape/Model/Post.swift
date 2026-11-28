import Foundation

/// What happens to the finished light on its way to the screen (docs/math.md, "Post"):
/// exposure, then a tone curve. Part of the scene (saved with it, undoable), but it only
/// changes the present pass: editing it re-presents the samples already gathered instead of
/// starting again (`ViewportRenderer`).
///
/// The defaults are the picture before step 9: ACES with the reference shader's ×1.1.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Post: Codable, Equatable {
    /// In stops: each +1 doubles the light before the tone curve. The default is the
    /// reference shader's ×1.1 (log₂ 1.1 ≈ +0.14).
    var exposure = Post.referenceExposure
    var toneMap = ToneMap.aces

    static let referenceExposure = log2(1.1)
    static let exposureRange: ClosedRange<Double> = -10...10

    /// The curve that squeezes light of any brightness into the screen's range.
    /// Raw values are the names in saved files.
    enum ToneMap: String, Codable, CaseIterable {
        /// Krzysztof Narkowicz's fit to the ACES film curve: contrasty, warm highlights.
        case aces
        /// Troy Sobotka's AgX (Blender's default): bright colours fade to white instead of clipping to neon.
        case agx
        /// John Hable's "Uncharted 2" filmic curve: a long, soft shoulder.
        case filmic
        /// x / (1 + x): never clips, flat and a little dull.
        case reinhard
        /// Nothing: light past white is clipped. For comparing.
        case none
    }
}

// MARK: Loading

nonisolated extension Post {
    /// A field missing from a saved file keeps its default: files from before step 9 open
    /// with the old look. An unknown tone map name (from a newer version) falls back to ACES.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Post()
        exposure = try c.decodeIfPresent(Double.self, forKey: .exposure) ?? d.exposure
        toneMap = (try? c.decodeIfPresent(ToneMap.self, forKey: .toneMap)) ?? d.toneMap
    }

    func clamped() -> Post {
        var post = self
        post.exposure = exposure.clamped(to: Self.exposureRange)
        return post
    }
}
