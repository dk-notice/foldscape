import simd

/// A second finish inside a band of a pattern (step 70e-1; the Surface review, UI-033). The
/// material's own Roughness, Metal, Coat and Micro-bump are the base, everywhere; where the
/// pattern's value (`source`, one of the gradient's eight) falls inside the band, the surface
/// takes the accent's values instead, and optionally a tint. A band, not a ramp, so the flat
/// faces can be polished while hollows and ridges both stay matte.
///
/// The band is `width` wide around `position`, and `feather` fades both edges inward in a
/// straight line (`weight(at:)`). Straight, not eased, because a `MaterialDriver` fades in a
/// straight line: only then can a scene saved with drivers open as a mask with the same
/// picture (`init(replacing:of:)`).
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct MaterialMask: Codable, Equatable {
    /// The pattern the band selects along, or `nil` while the mask is off.
    var source: Material.GradientSource? = nil
    /// The band's middle, as a value of the pattern.
    var position = 0.5
    /// The band's whole span.
    var width = 0.25
    /// How far in from each edge the accent takes to reach full strength; 0 is a sharp edge.
    var feather = 0.05
    /// The accent's finish. The defaults polish the band to metal in the surface's own colours.
    var roughness = 0.15
    var metal = 1.0
    var coat = 0.0
    /// The accent's Micro-bump amount; pattern and size are the material's (a second texture
    /// at every hit would cost render time).
    var bump = 0.0
    /// The accent's colour, and how much of it replaces the surface's own (0: none).
    var tint = ScreenColour.linear([1.0, 0.78, 0.34])
    var tintAmount = 0.0

    var isEnabled: Bool { source != nil }

    /// Wide enough for any driver's ramp as a band (`init(replacing:of:)`): a band that selects
    /// one end of a pattern reaches past that end.
    static let positionRange: ClosedRange<Double> = -10...12
    static let widthRange: ClosedRange<Double> = 0...24
    static let featherRange: ClosedRange<Double> = 0...8

    /// The band's edges, as values of the pattern.
    var lowEdge: Double { position - width / 2 }
    var highEdge: Double { position + width / 2 }

    /// Below this a feather counts as none (a sharp edge); `sampleMaterialDriver()`'s own
    /// threshold, so a driver with no ramp becomes a band with no feather.
    static let sharpFeather = 1e-4

    /// How much of the accent a point with this pattern value takes, 0…1. `maskWeight()` in
    /// `Shaders/PathTracer.h` is the same arithmetic.
    func weight(at value: Double) -> Double {
        guard feather >= Self.sharpFeather else {
            return value >= lowEdge && value <= highEdge ? 1 : 0
        }
        return min((value - lowEdge) / feather, (highEdge - value) / feather).clamped(to: 0...1)
    }
}

// MARK: Loading

nonisolated extension MaterialMask {
    private enum CodingKeys: String, CodingKey {
        case source, position, width, feather, roughness, metal, coat, bump, tint, tintAmount
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(source?.rawValue ?? "off", forKey: .source)
        try c.encode(position, forKey: .position)
        try c.encode(width, forKey: .width)
        try c.encode(feather, forKey: .feather)
        try c.encode(roughness, forKey: .roughness)
        try c.encode(metal, forKey: .metal)
        try c.encode(coat, forKey: .coat)
        try c.encode(bump, forKey: .bump)
        try c.encode(tint, forKey: .tint)
        try c.encode(tintAmount, forKey: .tintAmount)
    }

    /// A field missing from a saved file keeps its default; an unknown source is off.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = MaterialMask()
        if let raw = try c.decodeIfPresent(String.self, forKey: .source) {
            source = Material.GradientSource(rawValue: raw)
        } else {
            source = d.source
        }
        position = try c.decodeIfPresent(Double.self, forKey: .position) ?? d.position
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? d.width
        feather = try c.decodeIfPresent(Double.self, forKey: .feather) ?? d.feather
        roughness = try c.decodeIfPresent(Double.self, forKey: .roughness) ?? d.roughness
        metal = try c.decodeIfPresent(Double.self, forKey: .metal) ?? d.metal
        coat = try c.decodeIfPresent(Double.self, forKey: .coat) ?? d.coat
        bump = try c.decodeIfPresent(Double.self, forKey: .bump) ?? d.bump
        tint = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .tint) ?? d.tint
        tintAmount = try c.decodeIfPresent(Double.self, forKey: .tintAmount) ?? d.tintAmount
    }

    func clamped() -> MaterialMask {
        let d = MaterialMask()
        func finite(_ value: Double, _ range: ClosedRange<Double>, else fallback: Double) -> Double {
            value.isFinite ? value.clamped(to: range) : fallback
        }
        var mask = self
        mask.position = finite(position, Self.positionRange, else: d.position)
        mask.width = finite(width, Self.widthRange, else: d.width)
        mask.feather = finite(feather, Self.featherRange, else: d.feather)
        mask.roughness = finite(roughness, Material.amountRange, else: d.roughness)
        mask.metal = finite(metal, Material.amountRange, else: d.metal)
        mask.coat = finite(coat, Material.amountRange, else: d.coat)
        mask.bump = finite(bump, Material.bumpRange, else: d.bump)
        mask.tint = tint.clampedComponents(to: Material.colourRange)
        mask.tintAmount = finite(tintAmount, Material.amountRange, else: d.tintAmount)
        return mask
    }
}

// MARK: From material drivers

nonisolated extension MaterialMask {
    /// The band that selects what a driver's Min…Max ramp did: none of the accent at or before
    /// `rangeMin`, all of it at and past `rangeMax` (the other way round when Max is below Min).
    /// The ramp becomes one feathered edge; the band's other edge is put past the end of the
    /// pattern's values, by twice the feather so that its own fade never shows (once would do,
    /// but for rounding at the very end of the pattern).
    ///
    /// Where a pattern's values end: all but Strata are never below 0, and Creases, Curvature,
    /// Rim and Veining never above 1 (`evaluateDriver()` and `colourSources()` in the shaders).
    /// The others are given the whole of `Material.gradientBoundRange`, the room the gradient's
    /// own Min and Max have.
    static func band(source: Material.GradientSource, rangeMin: Double, rangeMax: Double)
        -> (position: Double, width: Double, feather: Double) {
        let span = rangeMax - rangeMin
        let feather = abs(span) < sharpFeather ? 0 : abs(span)
        let low: Double, high: Double
        if span < 0 && feather > 0 {
            let lowest = source == .strata ? Material.gradientBoundRange.lowerBound : 0
            high = rangeMin
            low = min(lowest, rangeMax) - 2 * feather
        } else {
            let endsAtOne: Set<Material.GradientSource> = [.crease, .curvature, .rim, .veining]
            let highest = endsAtOne.contains(source) ? 1 : Material.gradientBoundRange.upperBound
            low = rangeMin
            high = max(highest, rangeMax) + 2 * feather
        }
        return ((low + high) / 2, high - low, feather)
    }
}

nonisolated extension Material {
    /// How a scene saved before the Material Mask (step 70e-1) opens: Roughness, Metal and Coat
    /// drivers that share one pattern and range become the mask, and so does a driver that is
    /// the only one on. Each driver's Low becomes the base value and its High the accent's,
    /// which is the same picture: a driven value never showed the slider's own. A driver that
    /// disagrees with the others is left as it is, a pattern of its own, so nothing that could
    /// be made before is lost (owner, 2026-12-26). With no two alike, all are left.
    ///
    /// Run by the decoder only for a file with no `mask` key, so a scene saved since is never
    /// converted again, and only when every material of the file can be converted without
    /// adding a step between them (`blendWithoutAStep(_:)`).
    mutating func replaceSharedDriversWithMask() {
        let drivers: [(WritableKeyPath<Material, MaterialDriver>, base: WritableKeyPath<Material, Double>,
                       accent: WritableKeyPath<MaterialMask, Double>)] = [
            (\.roughnessDriver, \.roughness, \.roughness),
            (\.metalDriver, \.metal, \.metal),
            (\.coatDriver, \.coat, \.coat),
        ]
        func agrees(_ a: MaterialDriver, _ b: MaterialDriver) -> Bool {
            a.source == b.source && a.rangeMin == b.rangeMin && a.rangeMax == b.rangeMax
        }
        let enabled = drivers.filter { self[keyPath: $0.0].isEnabled }
        // The drivers that agree with the most others: all of them, or two of three.
        let groups = enabled.map { one in enabled.filter { agrees(self[keyPath: $0.0], self[keyPath: one.0]) } }
        guard let on = groups.max(by: { $0.count < $1.count }), on.count > 1 || enabled.count == 1,
              let first = on.first.map({ self[keyPath: $0.0] }), let source = first.source else { return }
        var mask = MaterialMask()
        mask.source = source
        (mask.position, mask.width, mask.feather) = MaterialMask.band(source: source, rangeMin: first.rangeMin,
                                                                      rangeMax: first.rangeMax)
        // A value with no driver is the same inside the band as outside it.
        mask.roughness = roughness
        mask.metal = metal
        mask.coat = coat
        mask.bump = bump
        for (driverPath, base, accent) in on {
            let driver = self[keyPath: driverPath]
            self[keyPath: base] = driver.low
            mask[keyPath: accent] = driver.high
            self[keyPath: driverPath].source = nil
        }
        self.mask = mask
    }

    /// Set in a decoder's `userInfo` to read a file from before the mask with its drivers as
    /// they were saved, none replaced by a mask.
    static let keepsDriversAsSaved = CodingUserInfoKey(rawValue: "keepsDriversAsSaved")!

    /// Whether a blend between any two of `materials` (a file's scene, Mixer B and timeline
    /// keys) is free of the two steps a mask can add where drivers had none. Each driver blends
    /// by itself, so drivers that differ from key to key still move smoothly; one mask per
    /// material can't always follow:
    ///
    /// - A value the mask sets in one material has a pattern of its own in another. The driver
    ///   wins over the mask from the first frame of the blend, starting from the base value,
    ///   so the accent drops out at once.
    /// - Two masks select along different patterns. The band changes pattern at the halfway
    ///   point, where two drivers on different values each kept their own.
    ///
    /// A file from before the mask that fails this keeps its drivers, in every material: one
    /// converted and one not is the first step again.
    static func blendWithoutAStep(_ materials: [Material]) -> Bool {
        let masked = materials.filter(\.mask.isEnabled)
        guard Set(masked.map(\.mask.source)).count <= 1 else { return false }
        let values: [(driver: KeyPath<Material, MaterialDriver>, base: KeyPath<Material, Double>,
                      accent: KeyPath<MaterialMask, Double>)] = [
            (\.roughnessDriver, \.roughness, \.roughness),
            (\.metalDriver, \.metal, \.metal),
            (\.coatDriver, \.coat, \.coat),
        ]
        return values.allSatisfy { value in
            let maskSetsIt = masked.contains {
                !$0[keyPath: value.driver].isEnabled && $0.mask[keyPath: value.accent] != $0[keyPath: value.base]
            }
            return !maskSetsIt || !materials.contains { $0[keyPath: value.driver].isEnabled }
        }
    }
}
