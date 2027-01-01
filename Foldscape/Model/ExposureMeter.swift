import Foundation

/// The Meter (step 80): how far to move Exposure so the bright end of the picture lands just
/// under white.
///
/// It reads the picture's linear light as the present pass has it just before the tone curve
/// (after exposure, bloom and the vignette: `PresentOutputSceneLight`), because the picture on
/// screen can't tell a glint one stop over white from one four stops over. "The bright end" is
/// a high percentile, not the maximum: a few stray sparkles shouldn't darken the whole picture.
/// The grade and the Tone Curve come after the tone curve and aren't counted.
nonisolated enum ExposureMeter {
    /// The share of the picture that stays darker than the metered bright end.
    /// A starting value: the owner chooses it on a render sheet (step 80).
    static let percentile = 0.99
    /// Where the bright end lands, as a screen value (white is 1).
    /// A starting value, chosen with `percentile`.
    static let landing = 0.95
    /// The picture is read in cells, about this many across: each cell's light is averaged,
    /// so a picture with few samples gathered isn't metered by its noise, and a glint smaller
    /// than a cell counts for less.
    static let cellsAcross = 256
    /// A change smaller than this isn't made: Exposure's tile shows hundredths of a stop.
    static let leastChange = 0.01

    /// The brightness of each cell of a picture of `width` × `height` pixels, four floats a
    /// pixel (red, green, blue, and a fourth that isn't read), rows top to bottom. A cell's
    /// brightness is its brightest channel: white is where the first channel clips.
    static func cellBrightnesses(rgba: [Float], width: Int, height: Int) -> [Float] {
        guard width > 0, height > 0, rgba.count >= width * height * 4 else { return [] }
        let side = max(Int((Double(width) / Double(cellsAcross)).rounded(.up)), 1)
        var cells: [Float] = []
        cells.reserveCapacity(((width + side - 1) / side) * ((height + side - 1) / side))
        for top in stride(from: 0, to: height, by: side) {
            for left in stride(from: 0, to: width, by: side) {
                var sum = SIMD3<Float>.zero
                var count: Float = 0
                for y in top..<min(top + side, height) {
                    for x in left..<min(left + side, width) {
                        let at = 4 * (y * width + x)
                        let pixel = SIMD3(rgba[at], rgba[at + 1], rgba[at + 2])
                        // Not a number: memory no frame has written, or a sample gone wrong.
                        guard pixel.x.isFinite, pixel.y.isFinite, pixel.z.isFinite else { continue }
                        sum += pixel
                        count += 1
                    }
                }
                if count > 0 { cells.append((sum / count).max()) }
            }
        }
        return cells
    }

    /// The brightness that `percentile` of these values are at or below; nil for a picture
    /// with no light in it.
    static func brightEnd(of brightnesses: [Float], percentile: Double = percentile) -> Double? {
        let sorted = brightnesses.filter { $0.isFinite && $0 >= 0 }.sorted()
        guard let brightest = sorted.last, brightest > 0 else { return nil }
        let index = Int((Double(sorted.count - 1) * percentile).rounded())
        let value = Double(sorted[min(max(index, 0), sorted.count - 1)])
        // A picture that is nearly all black (a small specimen on a black backdrop) can have
        // its percentile fall on the black: then the brightest light there is stands in.
        return value > 0 ? value : Double(brightest)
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
