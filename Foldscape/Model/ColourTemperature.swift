import Foundation

/// A light's colour as a temperature in kelvin: the colour of a glowing black body, candle
/// orange at 2000 K, about white at 6500 K, shade blue at 10000 K. A second way to *set* a
/// light's colour (step 84): the temperature is never stored. A scene keeps the colour, and
/// the temperature shown for a colour is the nearest one (`nearest(to:)`).
///
/// White is the screen's own white (D65, about 6500 K): there is no white balance to move it,
/// so 5500 K "daylight" comes out slightly warm.
nonisolated enum ColourTemperature {
    /// What the strip offers. Krystek's formula below holds from 1000 to 15000 K.
    static let range: ClosedRange<Double> = 2000...10000

    /// Where the black-body curve (the Planckian locus) is at `kelvin`, as CIE 1931 x, y.
    /// Krystek's approximation (M. Krystek, "An algorithm to calculate correlated colour
    /// temperature", Color Research & Application 10, 1985): a ratio of two quadratics for
    /// each of CIE 1960 u and v, then the standard change to x, y.
    static func chromaticity(kelvin: Double) -> SIMD2<Double> {
        let t = kelvin
        let u = (0.860117757 + 1.54118254e-4 * t + 1.28641212e-7 * t * t)
            / (1 + 8.42420235e-4 * t + 7.08145163e-7 * t * t)
        let v = (0.317398726 + 4.22806245e-5 * t + 4.20481691e-8 * t * t)
            / (1 - 2.89741816e-5 * t + 1.61456053e-7 * t * t)
        let d = 2 * u - 8 * v + 4
        return SIMD2(3 * u / d, 2 * v / d)
    }

    /// The colour of `kelvin` in linear light, its largest channel 1: a light's brightness is
    /// a setting of its own. A channel the screen can't show (blue, a little below 2000 K)
    /// is 0.
    static func colour(kelvin: Double) -> SIMD3<Double> {
        let xy = chromaticity(kelvin: kelvin.clamped(to: range))
        // x, y → XYZ with Y = 1, then XYZ → linear sRGB (IEC 61966-2-1's matrix, D65 white).
        let x = xy.x / xy.y, z = (1 - xy.x - xy.y) / xy.y
        let rgb = SIMD3(3.2404542 * x - 1.5371385 - 0.4985314 * z,
                        -0.9692660 * x + 1.8760108 + 0.0415560 * z,
                        0.0556434 * x - 0.2040259 + 1.0572252 * z)
            .clampedComponents(to: 0...Double.infinity)
        return rgb / max(rgb.x, rgb.y, rgb.z)
    }

    /// `kelvin`'s colour as bright as `colour` is (its largest channel kept), so setting a
    /// temperature leaves a colour's brightness alone, as the colour wheel does.
    static func colour(kelvin: Double, asBrightAs colour: SIMD3<Double>) -> SIMD3<Double> {
        self.colour(kelvin: kelvin) * max(colour.x, colour.y, colour.z, 0)
    }

    /// A channel may be this far from the curve's colour (both with their largest channel 1)
    /// and the colour still counts as a temperature: a little more than the rounding of a
    /// colour typed as whole percents of hue, saturation and brightness.
    static let onCurveTolerance = 0.02

    /// The temperature whose colour is nearest to `colour`, whatever its brightness, and
    /// whether the colour is that temperature's (`isOnCurve`) or only near it (a green, a
    /// magenta, a colour warmer than 2000 K). Black has no colour: nil.
    static func nearest(to colour: SIMD3<Double>) -> (kelvin: Double, isOnCurve: Bool)? {
        let peak = max(colour.x, colour.y, colour.z)
        guard peak > 0 else { return nil }
        let target = colour / peak
        func distance(_ mired: Double) -> Double {
            let d = self.colour(kelvin: 1e6 / mired) - target
            return (d * d).sum()
        }
        // Even steps of 1 / temperature (mireds), the scale colours are even on; the best
        // step, then a golden-section search between its neighbours. A scan first because
        // the distance of a colour far from the curve can dip twice.
        let low = 1e6 / range.upperBound, high = 1e6 / range.lowerBound
        let steps = 80
        let step = (high - low) / Double(steps)
        let best = (0...steps).min { distance(low + Double($0) * step) < distance(low + Double($1) * step) }!
        var a = max(low, low + Double(best - 1) * step), b = min(high, low + Double(best + 1) * step)
        let ratio = (5.0.squareRoot() - 1) / 2
        for _ in 0..<40 {
            let c = b - (b - a) * ratio, d = a + (b - a) * ratio
            if distance(c) < distance(d) { b = d } else { a = c }
        }
        let mired = (a + b) / 2
        // Whole kelvins: the search stops a hair short of a value, and 9999.999999 is 10000.
        let kelvin = (1e6 / mired).rounded().clamped(to: range)
        let off = abs(self.colour(kelvin: kelvin) - target)
        return (kelvin, max(off.x, off.y, off.z) <= onCurveTolerance)
    }
}
