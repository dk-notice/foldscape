import Foundation

/// What happens to the finished light on its way to the screen (docs/math.md, "Post"):
/// chromatic aberration, exposure, vignette, a tone curve, the grade, then grain. Part of the scene
/// (saved with it, undoable), and only changes the present pass: editing it re-presents the samples
/// already gathered instead of starting again (`ViewportRenderer`).
///
/// The defaults: AgX at +1.2 EV, every effect off.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Post: Codable, Equatable {
    /// In stops: each +1 doubles the light before the tone curve.
    var exposure = 1.2
    var toneMap = ToneMap.agx
    /// Darkens towards the corners, as a real lens does: the light at the very corner is
    /// multiplied by 0.45^vignette (the reference shader's shape at 1). 0 is off.
    var vignette = 0.0
    /// Film grain: random brightness per pixel, this much peak to peak in screen values
    /// (0.02 is the reference shader's). The same pattern every frame. 0 is off.
    var grain = 0.0
    /// Optical bloom intensity added in linear light before the tone curve (zero extra
    /// path-tracing samples). 0 is off.
    var bloom = 0.0
    /// Linear brightness above which pixels contribute to optical bloom (soft knee).
    var bloomThreshold = 1.0
    /// Spread of the multi-level bloom halo (0 tight core … 1 wide soft veil).
    var bloomRadius = 0.5
    /// Red is drawn from slightly further out than green and blue from slightly further in,
    /// by this fraction of the distance from the image's centre: coloured fringes that grow
    /// towards the edges (the reference shader's is 0.0015). 0 is off.
    var chromaticAberration = 0.0
    /// Depth-coupled chromatic aberration: scales spectral dispersion by distance from the
    /// focus plane (using primary hit depth carried in accumulation alpha). 0 is off.
    var depthAberration = 0.0
    /// Radial lens distortion: positive for barrel, negative for pincushion, with automatic
    /// edge-fit scaling so corners never clip black. 0 is off.
    var lensDistortion = 0.0
    /// Lift, gamma and gain, overall and per colour, after the tone curve.
    var grade = Grade()
    /// 5-point monotone cubic tone curve (Luma, R, G, B) after the grade. Identity by default.
    var curve = ToneCurveSpline()

    /// The factor the light is multiplied by: 2^exposure.
    var exposureScale: Double { exp2(exposure) }

    static let referenceExposure = log2(1.1)
    static let exposureRange: ClosedRange<Double> = -10...10
    static let vignetteRange: ClosedRange<Double> = 0...4
    static let grainRange: ClosedRange<Double> = 0...0.5
    static let bloomRange: ClosedRange<Double> = 0...2
    static let bloomThresholdRange: ClosedRange<Double> = 0...10
    static let bloomRadiusRange: ClosedRange<Double> = 0...1
    static let chromaticAberrationRange: ClosedRange<Double> = 0...0.05
    static let depthAberrationRange: ClosedRange<Double> = 0...0.05
    static let lensDistortionRange: ClosedRange<Double> = -0.5...0.5

    /// The curve that squeezes light of any brightness into the screen's range.
    /// Raw values are the names in saved files.
    enum ToneMap: String, Codable, CaseIterable {
        /// Krzysztof Narkowicz's fit to the ACES film curve: contrasty, warm highlights.
        case aces
        /// Troy Sobotka's AgX (Blender's default): bright colours fade to white instead of clipping to neon.
        case agx
        /// John Hable's "Uncharted 2" filmic curve: a long, soft shoulder.
        case filmic
        /// Hajime Uchimura's Gran Turismo curve: crisp highlight rolloff with preserved midtone contrast.
        case uchimura
    }
}

// MARK: Loading

nonisolated extension Post {
    /// A field missing from a saved file keeps its default; an unknown tone map name falls back to AgX.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Post()
        exposure = try c.decodeIfPresent(Double.self, forKey: .exposure) ?? d.exposure
        toneMap = (try? c.decodeIfPresent(ToneMap.self, forKey: .toneMap)) ?? d.toneMap
        vignette = try c.decodeIfPresent(Double.self, forKey: .vignette) ?? d.vignette
        grain = try c.decodeIfPresent(Double.self, forKey: .grain) ?? d.grain
        bloom = try c.decodeIfPresent(Double.self, forKey: .bloom) ?? d.bloom
        bloomThreshold = try c.decodeIfPresent(Double.self, forKey: .bloomThreshold) ?? d.bloomThreshold
        bloomRadius = try c.decodeIfPresent(Double.self, forKey: .bloomRadius) ?? d.bloomRadius
        chromaticAberration = try c.decodeIfPresent(Double.self, forKey: .chromaticAberration) ?? d.chromaticAberration
        depthAberration = try c.decodeIfPresent(Double.self, forKey: .depthAberration) ?? d.depthAberration
        lensDistortion = try c.decodeIfPresent(Double.self, forKey: .lensDistortion) ?? d.lensDistortion
        grade = try c.decodeIfPresent(Grade.self, forKey: .grade) ?? d.grade
        curve = try c.decodeIfPresent(ToneCurveSpline.self, forKey: .curve) ?? d.curve
    }

    func clamped() -> Post {
        var post = self
        post.exposure = exposure.clamped(to: Self.exposureRange)
        post.vignette = vignette.clamped(to: Self.vignetteRange)
        post.grain = grain.clamped(to: Self.grainRange)
        post.bloom = bloom.clamped(to: Self.bloomRange)
        post.bloomThreshold = bloomThreshold.clamped(to: Self.bloomThresholdRange)
        post.bloomRadius = bloomRadius.clamped(to: Self.bloomRadiusRange)
        post.chromaticAberration = chromaticAberration.clamped(to: Self.chromaticAberrationRange)
        post.depthAberration = depthAberration.clamped(to: Self.depthAberrationRange)
        post.lensDistortion = lensDistortion.clamped(to: Self.lensDistortionRange)
        post.grade = grade.clamped()
        post.curve = curve.clamped()
        return post
    }
}

nonisolated extension Post.ToneMap {
    /// The name in the inspector's Tone map menu.
    var name: String {
        switch self {
        case .aces: "ACES"
        case .agx: "AgX"
        case .filmic: "Filmic"
        case .uchimura: "Uchimura"
        }
    }
}
