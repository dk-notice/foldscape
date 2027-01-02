import Testing
@testable import Foldscape

/// A light's colour from a temperature (step 84): the black-body curve, its colour on screen,
/// and the temperature read back from a colour.
@Suite(.tags(.model))
nonisolated struct ColourTemperatureTests {
    /// The curve against published points of the Planckian locus (CIE 1931 x, y; 2856 K is
    /// CIE Illuminant A). Catches a mistyped coefficient, which a round trip can't.
    @Test(arguments: [(2000.0, 0.5267, 0.4133), (2856, 0.4476, 0.4074), (4000, 0.3805, 0.3768),
                      (6500, 0.3135, 0.3237), (10000, 0.2807, 0.2884)])
    func theCurveGoesThroughPublishedPoints(kelvin: Double, x: Double, y: Double) {
        let xy = ColourTemperature.chromaticity(kelvin: kelvin)
        #expect(abs(xy.x - x) < 0.002, "x at \(kelvin) K: \(xy.x)")
        #expect(abs(xy.y - y) < 0.002, "y at \(kelvin) K: \(xy.y)")
    }

    /// Low is orange, about 6500 K is white, high is blue, and it only gets cooler on the way
    /// up. Every colour is one a light may have, as bright as a channel goes.
    @Test func coloursRunFromOrangeThroughWhiteToBlue() {
        let warm = ColourTemperature.colour(kelvin: 2000)
        #expect(warm.x == 1 && warm.y < 0.4 && warm.z < 0.05)
        let white = ColourTemperature.colour(kelvin: 6500)
        #expect(min(white.x, white.y, white.z) > 0.9)
        let cool = ColourTemperature.colour(kelvin: 10000)
        #expect(cool.z == 1 && cool.x < 0.8)

        var lastWarmth = Double.infinity
        var outOfRange = 0, notCooler = 0
        for kelvin in stride(from: 2000.0, through: 10000, by: 50) {
            let c = ColourTemperature.colour(kelvin: kelvin)
            if c.min() < 0 || c.max() != 1 { outOfRange += 1 }
            let warmth = c.x / c.z
            if warmth >= lastWarmth { notCooler += 1 }
            lastWarmth = warmth
        }
        #expect(outOfRange == 0)
        #expect(notCooler == 0)
    }

    /// The strip shows the temperature it just set, whatever the colour's brightness: a drag
    /// would jitter otherwise, and a dim light's strip would read wrong.
    @Test(arguments: [2000.0, 2700, 3350, 5500, 6500, 8000, 10000], [1.0, 0.3, 0.02])
    func aTemperaturesColourReadsBackAsThatTemperature(kelvin: Double, brightness: Double) throws {
        let colour = ColourTemperature.colour(kelvin: kelvin, asBrightAs: SIMD3(0.1, 1, 0.2) * brightness)
        #expect(colour.max() == brightness)
        let read = try #require(ColourTemperature.nearest(to: colour))
        #expect(abs(read.kelvin - kelvin) < 1)
        #expect(read.isOnCurve)
    }

    /// A colour no lamp has still gets a place on the strip, marked as only near; black has
    /// none. A colour warmer than the strip's end sits at the end, also only near.
    @Test func aColourOffTheCurveIsOnlyNearATemperature() throws {
        let green = try #require(ColourTemperature.nearest(to: [0.2, 0.9, 0.3]))
        #expect(!green.isOnCurve)
        #expect(ColourTemperature.range.contains(green.kelvin))
        let red = try #require(ColourTemperature.nearest(to: [1, 0.05, 0]))
        #expect(!red.isOnCurve)
        #expect(red.kelvin < 2100)
        #expect(ColourTemperature.nearest(to: [0, 0, 0]) == nil)
        // A colour typed as whole percents next to the curve still counts as on it, and so
        // do plain white (a new light's) and the built-in suns: none opens marked.
        let typed = ColourTemperature.colour(kelvin: 3000) + SIMD3(0, 0.01, -0.01)
        for lamp in [typed, [1, 1, 1], Lighting.Colours.cool.sun, Lighting.Colours.neutral.sun, Lighting.Colours.warm.sun] {
            #expect(try #require(ColourTemperature.nearest(to: lamp)).isOnCurve, "\(lamp)")
        }
        // Half way between a warm and a cool lamp is neither.
        let between = (ColourTemperature.colour(kelvin: 2500) + ColourTemperature.colour(kelvin: 9000)) / 2
        #expect(try #require(ColourTemperature.nearest(to: between)).isOnCurve == false)
    }
}
