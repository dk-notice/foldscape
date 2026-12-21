import Foundation
import simd

/// Palette-wide Oklab LCH nudge applied to all active gradient stops at once.
/// Hue shifts in degrees (`-180...180`), chroma scales relatively (`-1...1`, where `0` is unchanged),
/// and lightness offsets Oklab `L` (`-0.4...0.4`).
nonisolated struct GradientTune: Equatable {
    var hueDegrees = 0.0
    var chromaScale = 0.0
    var lightnessOffset = 0.0

    var isIdentity: Bool {
        hueDegrees == 0 && chromaScale == 0 && lightnessOffset == 0
    }
}

nonisolated extension Material {
    /// Reverses the active gradient stops while keeping each stop's paired `Finish` and `Emission`
    /// attached. Unused tail stops stay where they are.
    mutating func reverseGradient() {
        var material = clamped()
        let count = material.gradientCount
        material.gradientColours[0..<count].reverse()
        material.gradientFinishes[0..<count].reverse()
        material.gradientEmissions[0..<count].reverse()
        self = material
    }

    /// Moves gradient stop `index` by `delta` (`-1` left, `+1` right) within the active stops,
    /// carrying its paired `Finish` and `Emission` along. Returns `true` when the order changed.
    @discardableResult
    mutating func moveGradientStop(from index: Int, by delta: Int) -> Bool {
        var material = clamped()
        let target = index + delta
        guard (0..<material.gradientCount).contains(index),
              (0..<material.gradientCount).contains(target),
              index != target else { return false }
        material.gradientColours.swapAt(index, target)
        material.gradientFinishes.swapAt(index, target)
        material.gradientEmissions.swapAt(index, target)
        self = material
        return true
    }

    /// Removes gradient stop `index` (down to `gradientCountRange.lowerBound`), shifting later
    /// active stops down together with their paired `Finish` and `Emission`. The removed stop is
    /// tucked at the end of the fixed-length array so nothing is lost if the count is raised again.
    @discardableResult
    mutating func removeGradientStop(at index: Int) -> Bool {
        var material = clamped()
        guard material.gradientCount > Self.gradientCountRange.lowerBound,
              (0..<material.gradientCount).contains(index) else { return false }
        let removedColour = material.gradientColours.remove(at: index)
        let removedFinish = material.gradientFinishes.remove(at: index)
        let removedEmission = material.gradientEmissions.remove(at: index)
        material.gradientColours.append(removedColour)
        material.gradientFinishes.append(removedFinish)
        material.gradientEmissions.append(removedEmission)
        material.gradientCount -= 1
        self = material
        return true
    }

    /// Returns a copy with all active gradient stops nudged in Oklab LCH (`GradientTune`).
    /// Perceived lightness stays steady across hue shifts, and every stop is clamped to valid
    /// linear reflectance (`Material.colourRange`).
    func tuningGradient(_ tune: GradientTune) -> Material {
        guard !tune.isIdentity else { return self }
        var material = clamped()
        let angle = tune.hueDegrees * .pi / 180
        let chromaFactor = max(0, 1 + tune.chromaScale)
        for index in 0..<material.gradientCount {
            let lab = Oklab.fromLinear(material.gradientColours[index])
            let chroma = hypot(lab.y, lab.z) * chromaFactor
            let hue = atan2(lab.z, lab.y) + angle
            let lightness = tune.lightnessOffset == 0
                ? lab.x
                : (lab.x + tune.lightnessOffset).clamped(to: 0.12...0.94)
            let shifted = SIMD3(lightness, cos(hue) * chroma, sin(hue) * chroma)
            material.gradientColours[index] = Oklab.toLinear(shifted).clampedComponents(to: Self.colourRange)
        }
        return material
    }

    /// Generates a 3D-safe harmonious Oklab palette (4–5 stops, restrained reflectance so darks
    /// never crush to holes and highlights stay below 0.82). Pass `seed` for repeatable results.
    static func harmonizedGradient(seed: UInt64? = nil) -> [SIMD3<Double>] {
        var rng = SplitMix64(seed: seed ?? UInt64.random(in: 1...UInt64.max))
        let baseHue = rng.nextUnit() * 2 * .pi
        let scheme = Int(rng.next() % 4)

        func makeColour(lightness: Double, chroma: Double, hue: Double) -> SIMD3<Double> {
            let lab = SIMD3(lightness.clamped(to: 0.30...0.84), cos(hue) * chroma, sin(hue) * chroma)
            return Oklab.toLinear(lab).clampedComponents(to: 0.01...0.82)
        }

        switch scheme {
        case 0:
            // Analogous mineral ramp (4 stops, smooth lightness arch)
            let spread = 0.45 + rng.nextUnit() * 0.35
            let chroma = 0.045 + rng.nextUnit() * 0.055
            return [
                makeColour(lightness: 0.34 + rng.nextUnit() * 0.06, chroma: chroma * 0.85, hue: baseHue - spread),
                makeColour(lightness: 0.56 + rng.nextUnit() * 0.06, chroma: chroma, hue: baseHue),
                makeColour(lightness: 0.78 + rng.nextUnit() * 0.05, chroma: chroma * 0.65, hue: baseHue + spread),
                makeColour(lightness: 0.50 + rng.nextUnit() * 0.08, chroma: chroma * 0.75, hue: baseHue + spread * 0.4),
            ]
        case 1:
            // Split-complementary (4 stops: deep anchor, muted mid, complementary accent, soft highlight)
            let accentHue = baseHue + .pi + (rng.nextUnit() - 0.5) * 0.7
            let baseChroma = 0.035 + rng.nextUnit() * 0.045
            let accentChroma = 0.08 + rng.nextUnit() * 0.055
            return [
                makeColour(lightness: 0.33 + rng.nextUnit() * 0.06, chroma: baseChroma, hue: baseHue),
                makeColour(lightness: 0.55 + rng.nextUnit() * 0.06, chroma: baseChroma * 0.8, hue: baseHue + 0.25),
                makeColour(lightness: 0.66 + rng.nextUnit() * 0.08, chroma: accentChroma, hue: accentHue),
                makeColour(lightness: 0.80 + rng.nextUnit() * 0.04, chroma: baseChroma * 0.5, hue: baseHue - 0.2),
            ]
        case 2:
            // Restrained stone + jewel accent (4 stops)
            let stoneChroma = 0.015 + rng.nextUnit() * 0.025
            let jewelHue = baseHue + 1.8 + rng.nextUnit() * 2.2
            let jewelChroma = 0.09 + rng.nextUnit() * 0.05
            return [
                makeColour(lightness: 0.34 + rng.nextUnit() * 0.05, chroma: stoneChroma, hue: baseHue),
                makeColour(lightness: 0.56 + rng.nextUnit() * 0.06, chroma: stoneChroma * 1.1, hue: baseHue + 0.15),
                makeColour(lightness: 0.62 + rng.nextUnit() * 0.08, chroma: jewelChroma, hue: jewelHue),
                makeColour(lightness: 0.78 + rng.nextUnit() * 0.05, chroma: stoneChroma * 0.8, hue: baseHue - 0.15),
            ]
        default:
            // Triadic 5-stop vivid-balanced ramp
            let chroma = 0.065 + rng.nextUnit() * 0.055
            return [
                makeColour(lightness: 0.36 + rng.nextUnit() * 0.06, chroma: chroma * 0.9, hue: baseHue),
                makeColour(lightness: 0.58 + rng.nextUnit() * 0.06, chroma: chroma, hue: baseHue + 2.094),
                makeColour(lightness: 0.76 + rng.nextUnit() * 0.05, chroma: chroma * 0.75, hue: baseHue + 4.188),
                makeColour(lightness: 0.52 + rng.nextUnit() * 0.06, chroma: chroma * 0.85, hue: baseHue + 1.047),
                makeColour(lightness: 0.70 + rng.nextUnit() * 0.06, chroma: chroma * 0.65, hue: baseHue - 0.4),
            ]
        }
    }
}

/// Small deterministic 64-bit PRNG (Steele et al., SplitMix64) for repeatable palette generation.
private nonisolated struct SplitMix64 {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }

    mutating func nextUnit() -> Double {
        Double(next() >> 11) * (1.0 / Double(1 << 53))
    }
}
