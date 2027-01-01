import Foundation

/// The Meter (step 80): how far to move Exposure so the bright end of the picture lands just
/// under white.
///
/// It reads the picture's linear light as the present pass has it just before the tone curve
/// (after exposure and the vignette: `PresentOutputSceneLight`), because the picture on
/// screen can't tell a glint one stop over white from one four stops over. "The bright end" is
/// a high percentile, not the maximum: a few stray sparkles shouldn't darken the whole picture.
/// Bloom, the grade and the Tone Curve aren't counted.
nonisolated enum ExposureMeter {
    /// The share of the picture that stays darker than the metered bright end.
    /// A starting value: the owner chooses it on a render sheet (step 80).
    static let percentile = 0.99
    /// Where the bright end lands, as a screen value (white is 1).
    /// A starting value, chosen with `percentile`.
    static let landing = 0.90
    /// A change smaller than this isn't made: Exposure's tile shows hundredths of a stop.
    static let leastChange = 0.01

    /// The brightness of each pixel of a picture, four floats a pixel (red, green, blue, and
    /// a fourth that isn't read). A pixel's brightness is its brightest channel: white is where
    /// the first channel clips. A pixel that isn't a number (memory no frame has written, a
    /// sample gone wrong) is left out.
    ///
    /// The pixels are not averaged into bigger cells to smooth the noise of a young picture: a
    /// lacy shape's white faces are full of dark holes, and a cell that mixes the two reads
    /// darker than the faces are. Tried with cells a 256th of the picture wide: Sierpinski
    /// Octahedron was metered a stop too bright in the window, its faces flat white.
    static func brightnesses(rgba: [Float]) -> [Float] {
        var values: [Float] = []
        values.reserveCapacity(rgba.count / 4)
        for at in stride(from: 0, to: rgba.count - 3, by: 4) {
            let brightest = max(rgba[at], rgba[at + 1], rgba[at + 2])
            if rgba[at].isFinite, rgba[at + 1].isFinite, rgba[at + 2].isFinite { values.append(brightest) }
        }
        return values
    }

    /// The brightness that `percentile` of these values are at or below; nil for a picture
    /// with no light in it.
    static func brightEnd(of brightnesses: [Float], percentile: Double = percentile) -> Double? {
        let sorted = brightnesses.filter { $0.isFinite && $0 >= 0 }.sorted()
        guard let brightest = sorted.last, brightest > 0 else { return nil }
        func value(in values: ArraySlice<Float>) -> Double {
            let index = values.startIndex + Int((Double(values.count - 1) * percentile).rounded())
            return Double(values[index])
        }
        let overall = value(in: sorted[...])
        if overall > 0 { return overall }
        // A picture that is nearly all black (a small specimen on a black backdrop) has its
        // percentile fall on the black: then the same percentile of its lit part stands in.
        let firstLit = sorted.firstIndex { $0 > 0 } ?? sorted.startIndex
        return value(in: sorted[firstLit...])
    }

    /// How many stops to add to Exposure so light shown at brightness `brightEnd` (linear,
    /// before the tone curve) lands at `landing` under `toneMap`.
    static func stops(toLand brightEnd: Double, toneMap: Post.ToneMap, landing: Double = landing) -> Double {
        let target = toneMap.greyLight(shownAt: linear(fromScreen: landing))
        return log2(target / max(brightEnd, .leastNormalMagnitude))
    }

    /// Exposure moved by `stops`, rounded to the hundredth its tile shows and kept in its
    /// range; nil when that is no change worth making.
    static func exposure(_ exposure: Double, movedBy stops: Double) -> Double? {
        guard stops.isFinite, abs(stops) >= leastChange else { return nil }
        let moved = (((exposure + stops) * 100).rounded() / 100).clamped(to: Post.exposureRange)
        return moved == exposure ? nil : moved
    }

    /// sRGB's decoding: the linear light behind a screen value.
    static func linear(fromScreen value: Double) -> Double {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
}
