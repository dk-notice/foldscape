import Foundation

/// A decoupled structural driver for one surface finish channel (Roughness, Metal, Coat, or
/// Emission; step 64b). Reuses `Material.GradientSource`'s 10 drivers and clamped `Min…Max`
/// windowing so surface properties can respond to a different geometric signal than base Color
/// (e.g. Orbit/Strata driving color while Curvature polishes convex edges or Creases add metallic
/// dust or crevice glow).
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct MaterialDriver: Codable, Equatable {
    /// Structural driver to sample, or `nil` when this channel uses its uniform/per-color value.
    var source: Material.GradientSource? = nil
    /// Driver value mapped to `low` (values at or below hold `low`; `rangeMax < rangeMin` inverts).
    var rangeMin = 0.0
    /// Driver value mapped to `high` (values at or above hold `high`).
    var rangeMax = 1.0
    /// Output value at `rangeMin`.
    var low: Double
    /// Output value at `rangeMax`.
    var high: Double
    /// How far the driven value replaces the point's own (always 1 except in a blend, like
    /// `CutFace.amount`). A blend uses it where the other end has a Roughness and Metal per color,
    /// which no single `low` and `high` can stand in for.
    var amount = 1.0

    var isEnabled: Bool { source != nil }

    /// Default Roughness driver: matte in crevices/lows (1.0) → polished on convex edges/highs (0.15).
    static let defaultRoughness = MaterialDriver(low: 1.0, high: 0.15)
    /// Default Metal driver: stone/dielectric (0.0) → full metal (1.0).
    static let defaultMetal = MaterialDriver(low: 0.0, high: 1.0)
    /// Default Coat driver: bare (0.0) → full clear coat (1.0).
    static let defaultCoat = MaterialDriver(low: 0.0, high: 1.0)
    /// Default Emission driver: dark (0.0) → glowing (3.0).
    static let defaultEmission = MaterialDriver(low: 0.0, high: 3.0)
}

// MARK: Loading

nonisolated extension MaterialDriver {
    private enum CodingKeys: String, CodingKey {
        case source, rangeMin, rangeMax, low, high, amount
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(source?.rawValue ?? "off", forKey: .source)
        try c.encode(rangeMin, forKey: .rangeMin)
        try c.encode(rangeMax, forKey: .rangeMax)
        try c.encode(low, forKey: .low)
        try c.encode(high, forKey: .high)
        // Written only in a kept blend, so other files read as before.
        if amount != 1 { try c.encode(amount, forKey: .amount) }
    }

    init(from decoder: Decoder) throws {
        try self.init(from: decoder, defaults: MaterialDriver(low: 0, high: 1))
    }

    /// A field missing from the file takes `defaults`'s: each channel has its own `low` and `high`
    /// (`defaultRoughness`, …), which only `Material` knows when it reads its drivers.
    init(from decoder: Decoder, defaults: MaterialDriver) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let raw = try c.decodeIfPresent(String.self, forKey: .source) {
            source = Material.GradientSource(rawValue: raw)
        } else {
            source = defaults.source
        }
        rangeMin = try c.decodeIfPresent(Double.self, forKey: .rangeMin) ?? defaults.rangeMin
        rangeMax = try c.decodeIfPresent(Double.self, forKey: .rangeMax) ?? defaults.rangeMax
        low = try c.decodeIfPresent(Double.self, forKey: .low) ?? defaults.low
        high = try c.decodeIfPresent(Double.self, forKey: .high) ?? defaults.high
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? defaults.amount
    }

    func clamped(valueRange: ClosedRange<Double>) -> MaterialDriver {
        var copy = self
        copy.rangeMin = rangeMin.clamped(to: Material.gradientBoundRange)
        copy.rangeMax = rangeMax.clamped(to: Material.gradientBoundRange)
        copy.low = low.clamped(to: valueRange)
        copy.high = high.clamped(to: valueRange)
        copy.amount = amount.clamped(to: Material.amountRange)
        return copy
    }
}
