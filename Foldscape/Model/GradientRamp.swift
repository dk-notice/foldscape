import simd

/// A material's gradient as the shader works it out (`gradientColour()` in PathTracer.h), set up
/// once so it can be sampled many times: u 0…1 runs through the colours in order and back to the
/// first, so repeats join without a seam; each step eases in and out (smoothstep) and blends in
/// Oklab. Values outside 0…1 wrap. Used for the inspector's preview strip, for resampling when two
/// gradients of different lengths blend (`Material.gradientStops`), and by tests.
nonisolated struct GradientRamp {
    /// The colours in use (the first `gradientCount`, clamped), already in Oklab.
    private let stops: [SIMD3<Double>]

    init(_ material: Material) {
        let material = material.clamped()
        stops = material.gradientColours.prefix(material.gradientCount).map(Oklab.fromLinear)
    }

    /// Builds a ramp directly from linear RGB colours (at least one, clamped to `Material.colourRange`).
    init(colours: [SIMD3<Double>]) {
        let valid = colours.isEmpty ? Material.defaultGradientColours : colours
        stops = valid.map { Oklab.fromLinear($0.clampedComponents(to: Material.colourRange)) }
    }

    /// The linear colour at `u`.
    func colour(at u: Double) -> SIMD3<Double> {
        let count = stops.count
        let x = (u - u.rounded(.down)) * Double(count)
        let i = Int(x.rounded(.down)) % count
        let j = (i + 1) % count
        let f = x - x.rounded(.down)
        let eased = f * f * (3 - 2 * f)
        let a = stops[i], b = stops[j]
        return simd_max(Oklab.toLinear(a + (b - a) * eased), .zero)
    }
}

nonisolated extension Material {
    /// The gradient's colour at `u` (see `GradientRamp`). Builds the ramp each call: to sample
    /// many times, build one `GradientRamp` and reuse it.
    func gradientColour(at u: Double) -> SIMD3<Double> {
        GradientRamp(self).colour(at: u)
    }

    /// The gradient's colours as `count` stops: its own when the count matches, otherwise its ramp
    /// sampled at `count` even steps.
    func gradientStops(_ count: Int) -> [SIMD3<Double>] {
        if count == gradientCount { return Array(gradientColours.prefix(count)) }
        let ramp = GradientRamp(self)
        // Clamped: Oklab there and back can land a hair past 1.
        return (0..<count).map { ramp.colour(at: Double($0) / Double(count)).clampedComponents(to: Material.colourRange) }
    }
}
