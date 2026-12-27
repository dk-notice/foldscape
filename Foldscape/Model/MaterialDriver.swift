import Foundation

/// A decoupled structural driver for one surface finish channel (Roughness, Metal, Coat, or
/// Emission; step 64b). Reuses `Material.GradientSource`'s 8 drivers and clamped `Min…Max`
/// windowing so surface properties can respond to a different geometric signal than base Color
/// (e.g. Orbit/Strata driving color while Curvature polishes convex edges or Creases add metallic
/// dust or crevice glow).
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct MaterialDriver: Codable, Equatable {
    /// Structural driver to sample, or `nil` when this channel uses its uniform value.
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
    /// On, and giving more than zero somewhere in its range (for Metal, Coat and Emission:
    /// the driver has something to show).
    var reachesAboveZero: Bool { isEnabled && (low > 0 || high > 0) }

    /// Default Roughness driver: matte in crevices/lows (1.0) → polished on convex edges/highs (0.15).
    static let defaultRoughness = MaterialDriver(low: 1.0, high: 0.15)
    /// Default Metal driver: stone/dielectric (0.0) → full metal (1.0).
    static let defaultMetal = MaterialDriver(low: 0.0, high: 1.0)
    /// Default Coat driver: bare (0.0) → full clear coat (1.0).
    static let defaultCoat = MaterialDriver(low: 0.0, high: 1.0)
    /// Default Emission driver: dark (0.0) → a glow that still shows the surface's detail
    /// (0.025). It was 3 until step 70-2b, which washed out every source tried (the Surface
    /// review, "Surface trials at 12–16 iterations").
    static let defaultEmission = MaterialDriver(low: 0.0, high: 0.025)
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
    }

    func clamped(valueRange: ClosedRange<Double>) -> MaterialDriver {
        var driver = self
        driver.rangeMin = rangeMin.isFinite ? rangeMin.clamped(to: Material.gradientBoundRange) : 0
        driver.rangeMax = rangeMax.isFinite ? rangeMax.clamped(to: Material.gradientBoundRange) : 1
        driver.low = low.isFinite ? low.clamped(to: valueRange) : valueRange.lowerBound
        driver.high = high.isFinite ? high.clamped(to: valueRange) : valueRange.upperBound
        return driver
    }
}
