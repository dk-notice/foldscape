import Foundation
import simd

/// Optional material override applied to the exposed cross-section of a Cutout (`dCutout > dFractal`
/// in `Shaders/DistanceEstimate.h`, step 64b): turns Slice or Sphere cutouts into true geodes (solid
/// or glowing interiors) or polished banded agates (`colourAmount == 0` keeps the fractal's interior
/// bands while overriding Roughness, Metal, Coat, and Emission).
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct CutFace: Codable, Equatable {
    var isEnabled = false
    /// Blend weight used during Mixer/Timeline crossfades between an enabled and disabled CutFace
    /// (always 1 when edited directly, like `Ground.amount` and `Fog.amount`).
    var amount = 1.0
    /// Linear reflectance of the solid cut face (default: warm mineral amber).
    var colour = ScreenColour.linear([0.82, 0.62, 0.34])
    /// 0: keep the fractal's interior bands (banded agate); 1: solid `colour` (geode core).
    var colourAmount = 1.0
    /// Surface Roughness on the cut face (default 0.15: polished stone / crystal).
    var roughness = 0.15
    /// Metallic share on the cut face (0 stone … 1 metal).
    var metal = 0.0
    /// Clear coat on the cut face (0 none … 1 full glaze).
    var coat = 0.0
    /// Emitted light multiplier on the cut face (`effectiveColour × emission`, 0 = off).
    var emission = 0.0

    /// Whether the cut face shines or has a coat when enabled.
    var hasShine: Bool {
        isEnabled && amount > 0 && (roughness < 1 || metal > 0 || coat > 0)
    }

    /// Whether the cut face emits light when enabled.
    var hasEmission: Bool {
        isEnabled && amount > 0 && emission > 0
    }
}

// MARK: Loading

nonisolated extension CutFace {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = CutFace()
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? d.isEnabled
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? d.amount
        colour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .colour) ?? d.colour
        colourAmount = try c.decodeIfPresent(Double.self, forKey: .colourAmount) ?? d.colourAmount
        roughness = try c.decodeIfPresent(Double.self, forKey: .roughness) ?? d.roughness
        metal = try c.decodeIfPresent(Double.self, forKey: .metal) ?? d.metal
        coat = try c.decodeIfPresent(Double.self, forKey: .coat) ?? d.coat
        emission = try c.decodeIfPresent(Double.self, forKey: .emission) ?? d.emission
    }

    func clamped() -> CutFace {
        var copy = self
        copy.amount = amount.clamped(to: Material.amountRange)
        copy.colour = colour.clampedComponents(to: Material.colourRange)
        copy.colourAmount = colourAmount.clamped(to: Material.amountRange)
        copy.roughness = roughness.clamped(to: Material.amountRange)
        copy.metal = metal.clamped(to: Material.amountRange)
        copy.coat = coat.clamped(to: Material.amountRange)
        copy.emission = emission.clamped(to: Material.emissionRange)
        return copy
    }
}
