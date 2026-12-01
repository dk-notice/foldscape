import simd

/// A named set of gradient colours (step 13b). Applying one writes its colours and count into the
/// material (`Material.apply`), so files store the colours themselves, never the name: a set can
/// be tweaked after applying it, and two scenes blend colour by colour.
///
/// Geode, Kaleido and Orchid were matched by eye to three fractal videos the owner liked
/// (2026-11-30): a geode's pink → navy → ochre, a five-colour kaleidoscope, and orchid cream,
/// magenta, purple and gold. Earth is the first four default plane colours. These four are kept
/// in the 0.2–0.6 reflectance range of real materials. The rest (`more`) are adapted from
/// FractalSet with a wider range (the rule is on `more`). All are written as screen colours and
/// converted, like every default (step 13a).
nonisolated struct GradientSet: Equatable {
    var name: String
    var colours: [SIMD3<Double>]

    static let geode = GradientSet(name: "Geode", screen: [[0.72, 0.36, 0.56], [0.12, 0.20, 0.36], [0.80, 0.58, 0.20]])
    static let kaleido = GradientSet(name: "Kaleido", screen: [[0.70, 0.12, 0.45], [0.12, 0.55, 0.52], [0.82, 0.60, 0.16],
                                                               [0.14, 0.18, 0.44], [0.84, 0.78, 0.64]])
    static let orchid = GradientSet(name: "Orchid", screen: [[0.86, 0.80, 0.78], [0.70, 0.20, 0.56], [0.28, 0.12, 0.40],
                                                             [0.76, 0.56, 0.24]])
    static let earth = GradientSet(name: "Earth", screen: [[0.70, 0.25, 0.14], [0.85, 0.60, 0.20], [0.35, 0.50, 0.25],
                                                           [0.25, 0.38, 0.58]])
    /// Twelve of FractalSet's built-in palettes (fractalset.com/assets, read 2026-11-30), made for 2D
    /// escape-time images: most run from near-black to white. On a lit surface black reads as a hole
    /// and white fills crevices with light, so each was remapped in Oklab (the owner asked): lightness
    /// squeezed into 0.36–0.86 (deep colour … cream), chroma kept relative to lightness so lifted darks
    /// stay colourful, hue-less blacks and whites given the next colour's hue, channels capped at 0.85
    /// reflectance, and the darker of two near-identical stops dropped to fit five.
    static let aurora = GradientSet(name: "Aurora", screen: [[0.10, 0.24, 0.62], [0.12, 0.35, 0.72], [0.03, 0.75, 0.71], [0.93, 0.50, 0.52], [0.77, 0.82, 0.93]])
    static let copper = GradientSet(name: "Copper", screen: [[0.53, 0.16, 0.01], [0.55, 0.30, 0.22], [0.75, 0.40, 0.23], [0.86, 0.59, 0.35], [0.84, 0.79, 0.70]])
    static let deepSea = GradientSet(name: "Deep Sea", screen: [[0.11, 0.34, 0.51], [0.11, 0.43, 0.63], [0.08, 0.59, 0.67], [0.20, 0.77, 0.67], [0.70, 0.82, 0.93]])
    static let fall = GradientSet(name: "Fall", screen: [[0.54, 0.07, 0.00], [0.50, 0.24, 0.20], [0.77, 0.29, 0.21], [0.93, 0.52, 0.19], [0.87, 0.75, 0.48]])
    static let gold = GradientSet(name: "Gold", screen: [[0.46, 0.24, 0.00], [0.55, 0.32, 0.13], [0.72, 0.48, 0.16], [0.85, 0.69, 0.32], [0.91, 0.78, 0.69]])
    static let ice = GradientSet(name: "Ice", screen: [[0.18, 0.31, 0.60], [0.16, 0.42, 0.78], [0.23, 0.61, 0.91], [0.54, 0.79, 0.89], [0.77, 0.82, 0.93]])
    static let jewelry = GradientSet(name: "Jewelry", screen: [[0.13, 0.28, 0.65], [0.19, 0.48, 0.93], [0.00, 0.59, 0.57], [0.93, 0.55, 0.25], [0.74, 0.80, 0.93]])
    static let plasma = GradientSet(name: "Plasma", screen: [[0.41, 0.27, 0.68], [0.60, 0.30, 0.89], [0.91, 0.36, 0.64], [0.93, 0.64, 0.22], [0.83, 0.81, 0.70]])
    static let sunset = GradientSet(name: "Sunset", screen: [[0.49, 0.17, 0.53], [0.65, 0.24, 0.52], [0.88, 0.33, 0.42], [0.93, 0.59, 0.32], [0.83, 0.80, 0.71]])
    static let tropical = GradientSet(name: "Tropical", screen: [[0.01, 0.33, 0.46], [0.00, 0.47, 0.65], [0.07, 0.73, 0.62], [0.65, 0.86, 0.22], [0.84, 0.80, 0.69]])
    static let twilight = GradientSet(name: "Twilight", screen: [[0.40, 0.21, 0.59], [0.50, 0.28, 0.68], [0.68, 0.36, 0.73], [0.89, 0.55, 0.50], [0.83, 0.78, 0.92]])
    /// Pastels made darker and more colourful (owner chose it for the default, step 17b): in Oklab,
    /// lightness × 0.72 and chroma × 2.2, channels capped at 0.85 reflectance, rounded.
    static let deepPastels = GradientSet(name: "Deep Pastels", screen: [[0.41, 0.00, 0.47], [0.66, 0.36, 0.48], [0.30, 0.59, 0.29],
                                                                       [0.44, 0.47, 0.69], [0.64, 0.44, 0.68]])
    static let pastels = GradientSet(name: "Pastels", screen: [[0.49, 0.34, 0.52], [0.84, 0.69, 0.74], [0.71, 0.84, 0.70], [0.74, 0.76, 0.87], [0.88, 0.78, 0.90]])

    /// The inspector's buttons, in order.
    static let featured = [geode, kaleido, orchid, earth]
    /// The inspector's More menu, alphabetical. FractalSet calls Jewelry "Jewellery"; US spelling on screen.
    static let more = [aurora, copper, deepPastels, deepSea, fall, gold, ice, jewelry, pastels, plasma, sunset, tropical, twilight]
    static let all = featured + more

    init(name: String, screen: [SIMD3<Double>]) {
        self.name = name
        colours = screen.map(ScreenColour.linear)
    }
}

nonisolated extension Material {
    /// Uses `colours` as the gradient: the first ones replace the gradient colours, the rest keep
    /// theirs (for when the count goes up again). Two to five colours; others are cut or ignored.
    mutating func applyGradient(_ colours: [SIMD3<Double>]) {
        guard colours.count >= Self.gradientCountRange.lowerBound else { return }
        var list = clamped().gradientColours
        for (index, colour) in colours.prefix(Self.gradientColourCount).enumerated() { list[index] = colour }
        gradientColours = list
        gradientCount = min(colours.count, Self.gradientCountRange.upperBound)
    }

    /// The plane colours in use (one per fold plane) as the gradient: a preset keeps its own
    /// palette. With a single plane there's nothing to blend, so it's paired with the banding's light.
    mutating func applyPlaneColoursToGradient(planeCount: Int) {
        let planes = Array(clamped().planeColours.prefix(max(planeCount, 1)))
        applyGradient(planes.count >= 2 ? planes : planes + [light])
    }
}
