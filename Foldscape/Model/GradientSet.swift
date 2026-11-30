import simd

/// A named set of gradient colours (step 13b). Applying one writes its colours and count into the
/// material (`Material.apply`), so files store the colours themselves, never the name: a set can
/// be tweaked after applying it, and two scenes blend colour by colour.
///
/// Geode, Kaleido and Orchid were matched by eye to three fractal videos the owner liked
/// (2026-11-30): a geode's pink → navy → ochre, a five-colour kaleidoscope, and orchid cream,
/// magenta, purple and gold. Earth is the first four default plane colours. Written as screen
/// colours and converted, like every default (step 13a), and kept dark enough to sit in the
/// 0.2–0.6 reflectance range of real materials.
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
    /// In the order the inspector shows them.
    static let all = [geode, kaleido, orchid, earth]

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
