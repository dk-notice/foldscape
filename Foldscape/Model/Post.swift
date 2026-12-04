import Foundation

/// What happens to the finished light on its way to the screen (docs/math.md, "Post"):
/// chromatic aberration, exposure, vignette, a tone curve, the grade, then grain. Part of the scene
/// (saved with it, undoable), but it only changes the present pass: editing it re-presents the samples already gathered instead of
/// starting again (`ViewportRenderer`).
///
/// The defaults: AgX at +1.2 EV (AgX since step 13a: it keeps hue as colours brighten, and the
/// darker step 13a colours need the light; +2 EV until step 17b), every effect off. Before 13a: ACES at the reference's ×1.1.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Post: Codable, Equatable {
    /// In stops: each +1 doubles the light before the tone curve. The default (step 17b) suits
    /// the default gradient; step 13a's earth colours used +2.
    var exposure = 1.2
    var toneMap = ToneMap.agx
    /// Darkens towards the corners, as a real lens does: the light at the very corner is
    /// multiplied by 0.45^vignette (the reference shader's shape at 1). 0 is off.
    var vignette = 0.0
    /// Film grain: random brightness per pixel, this much peak to peak in screen values
    /// (0.02 is the reference shader's). The same pattern every frame. 0 is off.
    var grain = 0.0
    /// Red is drawn from slightly further out than green and blue from slightly further in,
    /// by this fraction of the distance from the image's centre: coloured fringes that grow
    /// towards the edges (the reference shader's is 0.0015). 0 is off.
    var chromaticAberration = 0.0
    /// Lift, gamma and gain, overall and per colour, after the tone curve.
    var grade = Grade()
    /// Glow round the shape's edges (step 25b), added to the light after exposure. Off by default.
    var glow = Glow()

    /// The factor the light is multiplied by: 2^exposure.
    var exposureScale: Double { exp2(exposure) }

    static let referenceExposure = log2(1.1)
    static let exposureRange: ClosedRange<Double> = -10...10
    static let vignetteRange: ClosedRange<Double> = 0...4
    static let grainRange: ClosedRange<Double> = 0...0.5
    static let chromaticAberrationRange: ClosedRange<Double> = 0...0.05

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
    /// What a file that leaves the post settings out meant: it was saved before step 9, with
    /// ACES at ×1.1, and must keep that look rather than pick up today's defaults.
    static let forOlderFiles = Post(exposure: referenceExposure, toneMap: .aces)

    /// A field missing from a saved file keeps its old value (`forOlderFiles`), so files from
    /// before step 9 open with their look. An unknown tone map name (from a newer version) falls
    /// back to ACES too.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Post.forOlderFiles
        exposure = try c.decodeIfPresent(Double.self, forKey: .exposure) ?? d.exposure
        toneMap = (try? c.decodeIfPresent(ToneMap.self, forKey: .toneMap)) ?? d.toneMap
        vignette = try c.decodeIfPresent(Double.self, forKey: .vignette) ?? d.vignette
        grain = try c.decodeIfPresent(Double.self, forKey: .grain) ?? d.grain
        chromaticAberration = try c.decodeIfPresent(Double.self, forKey: .chromaticAberration) ?? d.chromaticAberration
        grade = try c.decodeIfPresent(Grade.self, forKey: .grade) ?? d.grade
        glow = try c.decodeIfPresent(Glow.self, forKey: .glow) ?? d.glow
    }

    func clamped() -> Post {
        var post = self
        post.exposure = exposure.clamped(to: Self.exposureRange)
        post.vignette = vignette.clamped(to: Self.vignetteRange)
        post.grain = grain.clamped(to: Self.grainRange)
        post.chromaticAberration = chromaticAberration.clamped(to: Self.chromaticAberrationRange)
        post.grade = grade.clamped()
        post.glow = glow.clamped()
        return post
    }

    /// The part of the post settings the samples depend on: only the glow's size, while it shows
    /// (the renderer sums the glow per pixel at that size; its strength and colour are applied in
    /// the present pass). Everything else at its default. The window restarts when this changes.
    var forSamples: Post {
        var post = Post()
        if glow.sampledSize > 0 {
            post.glow.isShown = true
            // Any strength above 0 gathers the same samples; set, not left to the default, so a
            // default of 0 couldn't make the window gather none (step 34d).
            post.glow.strength = 1
            post.glow.size = glow.size
        }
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
        case .reinhard: "Reinhard"
        case .none: "None (clip)"
        }
    }
}
