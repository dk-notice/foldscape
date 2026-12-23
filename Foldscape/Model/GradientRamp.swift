import simd

/// A material's gradient as the shader works it out (`gradientColour()` in PathTracer.h), set up
/// once so it can be sampled many times: in Wrap mode, u 0…1 runs through the colours in order and
/// back to the first so repeats join without a seam; in Clamp mode, u 0…1 runs from the first stop
/// to the last without looping. Each step eases in and out (smoothstep) and blends in Oklab.
/// Used for the inspector's preview strip, for resampling when two gradients of different lengths
/// blend (`Material.gradientStops`), and by tests.
nonisolated struct GradientRamp {
    /// The colours in use (the first `gradientCount`, clamped), already in Oklab.
    private let stops: [SIMD3<Double>]
    /// False: looping Wrap ramp. True: non-looping Clamp ramp (`stops.first` at 0, `stops.last` at 1).
    let isClamped: Bool

    init(_ material: Material) {
        let material = material.clamped()
        stops = material.gradientColours.prefix(material.gradientCount).map(Oklab.fromLinear)
        isClamped = material.gradientClamp
    }

    /// Builds a ramp directly from linear RGB colours (at least one, clamped to `Material.colourRange`).
    init(colours: [SIMD3<Double>], isClamped: Bool = false) {
        let valid = colours.isEmpty ? Material.defaultGradientColours : colours
        stops = valid.map { Oklab.fromLinear($0.clampedComponents(to: Material.colourRange)) }
        self.isClamped = isClamped
    }

    /// Maps a scalar `driver` through `material`'s Wrap (`driver * repeat + offset`) or Clamp
    /// (`clamp((driver - min) / (max - min), 0, 1)`) window, matching `gradientSample()` in PathTracer.h.
    static func mappedDriver(_ driver: Double, material: Material) -> Double {
        if material.gradientClamp {
            let span = material.gradientMax - material.gradientMin
            if abs(span) < 1e-4 {
                return driver >= material.gradientMin ? 1 : 0
            }
            return ((driver - material.gradientMin) / span).clamped(to: 0...1)
        }
        return driver * material.gradientRepeat + material.gradientOffset
    }

    /// The linear colour at `u`.
    func colour(at u: Double) -> SIMD3<Double> {
        let count = stops.count
        if count <= 1 { return simd_max(Oklab.toLinear(stops[0]), .zero) }
        let segment = Self.segment(at: u, count: count, isClamped: isClamped)
        let a = stops[segment.i], b = stops[segment.j]
        return simd_max(Oklab.toLinear(a + (b - a) * segment.eased), .zero)
    }

    /// Where `u` falls on a ramp of `count` stops (at least 2): the two stops it lies between and
    /// how far from the first to the second, eased (smoothstep). Colours and emissions both
    /// resample through this, so they can't drift apart.
    static func segment(at u: Double, count: Int, isClamped: Bool) -> (i: Int, j: Int, eased: Double) {
        let i: Int, j: Int, f: Double
        if isClamped {
            let x = u.clamped(to: 0...1) * Double(count - 1)
            i = min(Int(x.rounded(.down)), count - 2)
            j = i + 1
            f = (x - Double(i)).clamped(to: 0...1)
        } else {
            let x = (u - u.rounded(.down)) * Double(count)
            i = Int(x.rounded(.down)) % count
            j = (i + 1) % count
            f = x - x.rounded(.down)
        }
        return (i, j, f * f * (3 - 2 * f))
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
        let divisor = gradientClamp ? Double(max(count - 1, 1)) : Double(count)
        // Clamped: Oklab there and back can land a hair past 1.
        return (0..<count).map { ramp.colour(at: Double($0) / divisor).clampedComponents(to: Material.colourRange) }
    }
}
