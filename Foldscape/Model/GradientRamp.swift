import Foundation
import simd

/// A material's gradient as the shader works it out (`gradientSample()` in PathTracer.h), set up
/// once so it can be sampled many times: in Wrap mode, u 0…1 runs around the circle through the
/// stops in order and back across the wrap segment to stop 0; in Clamp mode, u 0…1 runs from the
/// first stop to the last without looping (holding stop 0 below its position and the last stop
/// above its position). Each segment shapes its transition via its midpoint bias and the ramp's
/// `GradientCurve` (`Smooth`, `Linear`, or `Step`), blending colours in Oklab.
/// Used for the inspector's ramp preview, stop insertion, resampling during blends, and tests.
nonisolated struct GradientRamp {
    /// The colours in use (the first `gradientCount`, clamped), already in Oklab.
    private let stops: [SIMD3<Double>]
    /// Linear emission brightness per active stop.
    private let emissions: [Double]
    /// Sorted stop positions in `0…1` (same count as `stops`).
    private let positions: [Double]
    /// Per-segment midpoints in `0.05…0.95` (same count as `stops`).
    private let midpoints: [Double]
    let curve: Material.GradientCurve
    /// False: looping Wrap ramp. True: non-looping Clamp ramp.
    let isClamped: Bool
    /// True when stops are evenly spaced, midpoints are 0.5, and curve is Smooth: takes the exact
    /// original arithmetic so existing scenes and presets stay bit-identical.
    private let isUniform: Bool

    init(_ material: Material) {
        let material = material.clamped()
        let count = material.gradientCount
        stops = material.gradientColours.prefix(count).map(Oklab.fromLinear)
        emissions = Array(material.gradientEmissions.prefix(count))
        positions = Array(material.gradientPositions.prefix(count))
        midpoints = Array(material.gradientMidpoints.prefix(count))
        curve = material.gradientCurve
        isClamped = material.gradientClamp
        isUniform = material.isUniformGradientRamp
    }

    /// Builds a uniform Smooth ramp directly from linear RGB colours (at least one, clamped to
    /// `Material.colourRange`).
    init(colours: [SIMD3<Double>], isClamped: Bool = false) {
        let valid = colours.isEmpty ? Array(Material.defaultGradientColours.prefix(5)) : colours
        let count = valid.count
        stops = valid.map { Oklab.fromLinear($0.clampedComponents(to: Material.colourRange)) }
        emissions = Array(repeating: 0, count: count)
        let divisor = Double(isClamped ? max(count - 1, 1) : count)
        positions = (0..<count).map { Double($0) / divisor }
        midpoints = Array(repeating: 0.5, count: count)
        curve = .smooth
        self.isClamped = isClamped
        isUniform = true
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

    /// Where a raw driver value lands along the ramp's bar, 0…1 (step 70b-2), and whether Clamp
    /// cut it off: `side` is −1 below Min (shown as the first stop), +1 above Max (the last), else 0.
    /// In Wrap mode every value lands somewhere on the loop, so `side` is always 0.
    static func barPosition(ofDriver driver: Double, material: Material) -> (u: Double, side: Int) {
        guard driver.isFinite else { return (0, 0) }
        if material.gradientClamp {
            let span = material.gradientMax - material.gradientMin
            if abs(span) < 1e-4 { return (driver >= material.gradientMin ? 1 : 0, 0) }
            let w = (driver - material.gradientMin) / span
            return (w.clamped(to: 0...1), w < 0 ? -1 : (w > 1 ? 1 : 0))
        }
        let u = driver * material.gradientRepeat + material.gradientOffset
        return (u - u.rounded(.down), 0)
    }

    /// How much of the colour at `u` is stop `stop`'s own, 0…1: 1 at the stop, falling to 0 at
    /// its neighbours along each segment's curve (step 70b-2's band highlight).
    func weight(ofStop stop: Int, at u: Double) -> Double {
        let seg = segment(at: u)
        return (seg.i == stop ? 1 - seg.eased : 0) + (seg.j == stop ? seg.eased : 0)
    }

    /// The linear colour at `u`.
    func colour(at u: Double) -> SIMD3<Double> {
        let count = stops.count
        if count <= 1 { return simd_max(Oklab.toLinear(stops[0]), .zero) }
        let seg = segment(at: u)
        let a = stops[seg.i], b = stops[seg.j]
        return simd_max(Oklab.toLinear(a + (b - a) * seg.eased), .zero)
    }

    /// The interpolated scalar emission brightness at `u` (for inserting stops and resampling blends).
    func emission(at u: Double) -> Double {
        let count = emissions.count
        if count <= 1 { return emissions.first ?? 0 }
        let seg = segment(at: u)
        return Blend.value(emissions[seg.i], emissions[seg.j], seg.eased)
    }

    /// Where `u` falls on this ramp: the two stops it lies between and how far from the first to
    /// the second, after midpoint bias and curve shaping.
    func segment(at u: Double) -> (i: Int, j: Int, eased: Double) {
        guard u.isFinite else { return (0, 0, 0) }
        let count = stops.count
        if isUniform {
            return Self.segment(at: u, count: count, isClamped: isClamped)
        }
        let w: Double
        if isClamped {
            w = u.clamped(to: 0...1)
            if w <= positions[0] {
                return (0, 0, 0)
            }
            if w >= positions[count - 1] {
                return (count - 1, count - 1, 0)
            }
        } else {
            w = u - u.rounded(.down)
            if w < positions[0] || w >= positions[count - 1] {
                // The wrap segment, from the last stop round to the first.
                let span = (positions[0] + 1.0) - positions[count - 1]
                let offset = w < positions[0] ? (w + 1.0 - positions[count - 1]) : (w - positions[count - 1])
                let t = span > 1e-6 ? (offset / span).clamped(to: 0...1) : 0.0
                return (count - 1, 0, Self.shape(t, midpoint: midpoints[count - 1], curve: curve))
            }
        }
        // Between two stops: the last one at or before `w`, and the one after it.
        var i = 0
        for idx in 0..<(count - 1) where positions[idx] <= w {
            i = idx
        }
        let span = positions[i + 1] - positions[i]
        let t = span > 1e-6 ? ((w - positions[i]) / span).clamped(to: 0...1) : 1.0
        return (i, i + 1, Self.shape(t, midpoint: midpoints[i], curve: curve))
    }

    /// Standard power-curve midpoint bias (`t = midpoint` maps to `0.5`) followed by `curve`.
    /// Must match `shapeGradientFactor()` in `Shaders/PathTracer.h`.
    static func shape(_ t: Double, midpoint m: Double, curve: Material.GradientCurve) -> Double {
        let clampedT = t.clamped(to: 0...1)
        let clampedM = m.clamped(to: Material.gradientMidpointRange)
        switch curve {
        case .step:
            return clampedT < clampedM ? 0.0 : 1.0
        case .linear:
            return bias(clampedT, midpoint: clampedM)
        case .smooth:
            let b = bias(clampedT, midpoint: clampedM)
            return b * b * (3 - 2 * b)
        }
    }

    private static func bias(_ t: Double, midpoint m: Double) -> Double {
        if t <= 0 { return 0 }
        if t >= 1 { return 1 }
        if abs(m - 0.5) < 1e-5 { return t }
        return pow(t, log(0.5) / log(m))
    }

    /// Uniform-ramp segment helper: where `u` falls on a uniform Smooth ramp of `count` stops.
    static func segment(at u: Double, count: Int, isClamped: Bool) -> (i: Int, j: Int, eased: Double) {
        guard u.isFinite else { return (0, 0, 0) }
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
        let material = clamped()
        if count == material.gradientCount { return Array(material.gradientColours.prefix(count)) }
        let ramp = GradientRamp(material)
        let divisor = material.gradientClamp ? Double(max(count - 1, 1)) : Double(count)
        // Clamped: Oklab there and back can land a hair past 1.
        return (0..<count).map { ramp.colour(at: Double($0) / divisor).clampedComponents(to: Material.colourRange) }
    }

    /// Active stops padded to `targetCount` (>= `gradientCount`) for Mixer and Timeline blending:
    /// extra copies of existing stops, so the padded ramp is this ramp exactly, whatever its
    /// curve and midpoints, and a blend starts from the picture it had (review #14; until then
    /// the widest segment was split in two with midpoints of 0.5, which moved a Step ramp's bands
    /// and shifted a Smooth ramp's colours at the blend's first instant). Which stops get the
    /// copies depends on this ramp alone, so Swap A ↔ B stays symmetric.
    func expandedGradientStops(to targetCount: Int)
        -> (colours: [SIMD3<Double>], emissions: [Double], positions: [Double], midpoints: [Double])
    {
        let material = clamped()
        let used = material.gradientCount
        let cols = Array(material.gradientColours.prefix(used))
        let emits = Array(material.gradientEmissions.prefix(used))
        let pos = Array(material.gradientPositions.prefix(used))
        let mids = Array(material.gradientMidpoints.prefix(used))
        guard targetCount > used else { return (cols, emits, pos, mids) }

        // Where the ramp has most room for another stop: the middle of the widest gap, again and
        // again, counting the places already taken (step 70b-1's subdivision). Each place gives a
        // copy to the stop nearest to it (round the loop in Wrap; a tie goes to the stop with fewer
        // copies, then to the earlier one), so the copies spread along the ramp instead of piling
        // on one stop.
        var copies = Array(repeating: 1, count: used)
        var places = pos
        while places.count < targetCount {
            let n = places.count
            var widest = -1.0
            var place = 0.0
            var insertAt = 0
            for k in 0..<(n - 1) where places[k + 1] - places[k] > widest {
                widest = places[k + 1] - places[k]
                place = 0.5 * (places[k] + places[k + 1])
                insertAt = k + 1
            }
            if !material.gradientClamp, (places[0] + 1.0) - places[n - 1] > widest {
                // The wrap gap, from the last place round to the first.
                let raw = places[n - 1] + 0.5 * ((places[0] + 1.0) - places[n - 1])
                place = raw >= 1.0 ? raw - 1.0 : raw
                insertAt = place < places[0] ? 0 : n
            }
            places.insert(place, at: insertAt)

            var nearest = 0
            var nearestGap = Double.infinity
            for (index, stop) in pos.enumerated() {
                var gap = abs(place - stop)
                if !material.gradientClamp { gap = min(gap, 1 - gap) }
                let tied = abs(gap - nearestGap) <= 1e-12
                if gap < nearestGap - 1e-12 || (tied && copies[index] < copies[nearest]) {
                    nearestGap = gap
                    nearest = index
                }
            }
            copies[nearest] += 1
        }

        // A stop's copies sit on it in its colour. Only the last of them carries the stop's
        // midpoint: it starts the segment to the next stop, and the segments between copies have
        // no length (`GradientRamp.segment(at:)` and `gradientSample()` never land in one).
        var result = (colours: [SIMD3<Double>](), emissions: [Double](), positions: [Double](), midpoints: [Double]())
        for index in 0..<used {
            for copy in 1...copies[index] {
                result.colours.append(cols[index])
                result.emissions.append(emits[index])
                result.positions.append(pos[index])
                result.midpoints.append(copy == copies[index] ? mids[index] : 0.5)
            }
        }
        return result
    }
}
