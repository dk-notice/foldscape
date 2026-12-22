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
        case source, rangeMin, rangeMax, low, high
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(source?.rawValue ?? "off", forKey: .source)
        try c.encode(rangeMin, forKey: .rangeMin)
        try c.encode(rangeMax, forKey: .rangeMax)
        try c.encode(low, forKey: .low)
        try c.encode(high, forKey: .high)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let raw = try c.decodeIfPresent(String.self, forKey: .source) {
            source = Material.GradientSource(rawValue: raw)
        } else {
            source = nil
        }
        rangeMin = try c.decodeIfPresent(Double.self, forKey: .rangeMin) ?? 0.0
        rangeMax = try c.decodeIfPresent(Double.self, forKey: .rangeMax) ?? 1.0
        low = try c.decodeIfPresent(Double.self, forKey: .low) ?? 0.0
        high = try c.decodeIfPresent(Double.self, forKey: .high) ?? 1.0
    }

    func clamped(valueRange: ClosedRange<Double>) -> MaterialDriver {
        var copy = self
        copy.rangeMin = rangeMin.clamped(to: Material.gradientBoundRange)
        copy.rangeMax = rangeMax.clamped(to: Material.gradientBoundRange)
        copy.low = low.clamped(to: valueRange)
        copy.high = high.clamped(to: valueRange)
        return copy
    }
}
