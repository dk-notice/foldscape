import Foundation

/// The arithmetic of one inspector slider: where a value sits along the bar (a fraction, 0 at the
/// left end and 1 at the right), which value a place on the bar means, where the filled part
/// starts, and how far a drag moves it. No views here, so `SliderTravelTests` can check it.
nonisolated struct SliderTravel: Equatable {
    /// How values are spread along the bar. `linear`: evenly. `logarithmic`: evenly in powers of
    /// ten, for a range that never reaches zero (a distance, a size). `curved`: from zero, with
    /// the small values spread out and zero still at the left end, for a brightness or a
    /// strength where 0 means off (the taper of an audio fader). `reciprocal`: evenly in
    /// 1 / value, for a color temperature: colors are even in mireds (a million / kelvin), so
    /// 2000 to 3333 K gets as much of the bar as 3333 to 10000 K.
    enum Scale { case linear, logarithmic, curved, reciprocal }

    /// On a curved bar the value is the range's top × place²: the bottom quarter of the range
    /// gets half the bar. (Chosen on step 28b's sheets, where renders at places evenly spaced
    /// along the bar should look about evenly different: with a cube the first three of seven
    /// looked alike, with a straight bar the last three or four.)
    static let curvePower = 2.0

    let range: ClosedRange<Double>
    let scale: Scale
    /// Values snap to whole multiples of this (Iterations: 1). Nil: any value.
    let step: Double?
    /// A curved bar's power, `curvePower` but for a bar whose useful values are a far smaller
    /// share of its range than a quarter (a glow: `InspectorBars.swift`, `emissionDriver`).
    let power: Double

    init(range: ClosedRange<Double>, scale: Scale = .linear, step: Double? = nil, power: Double = curvePower) {
        // log10 of zero or less has no place on the bar.
        precondition(scale != .logarithmic || range.lowerBound > 0, "a logarithmic slider's range must be above zero")
        precondition(scale != .curved || range.lowerBound == 0, "a curved slider's range must start at zero")
        precondition(scale != .reciprocal || range.lowerBound > 0, "a reciprocal slider's range must be above zero")
        self.range = range
        self.scale = scale
        self.step = step
        self.power = power
    }

    /// Where `value` sits along the bar. A value past the range (typed into the box, which may
    /// allow more) pins the bar at that end.
    func fraction(of value: Double) -> Double {
        let (low, high) = ends
        guard high != low else { return 0 }
        let along = switch scale {
        case .linear: value
        case .logarithmic: log10(max(value, range.lowerBound))
        case .curved: pow(max(value, 0), 1 / power)
        case .reciprocal: 1 / max(value, range.lowerBound)
        }
        return ((along - low) / (high - low)).clamped(to: 0...1)
    }

    /// The value at a place on the bar.
    func value(at fraction: Double) -> Double {
        let (low, high) = ends
        let along = low + (high - low) * fraction.clamped(to: 0...1)
        let value = switch scale {
        case .linear: along
        case .logarithmic: pow(10, along)
        case .curved: pow(along, power)
        case .reciprocal: 1 / along
        }
        // On a curved bar the first points from zero are values a tile shows as 0 (a fourth
        // power's first 8%): they are 0, so a glow isn't on while its number reads off.
        if scale == .curved, value < Self.smallestNudge / 2 { return range.lowerBound }
        // The right end is the range's top to the last bit: a cube root cubed is not (90
        // came back as 89.99999999999996).
        if scale == .curved, fraction >= 1 { return range.upperBound }
        guard let step else { return value.clamped(to: range) }
        return ((value / step).rounded() * step).clamped(to: range)
    }

    /// Where the filled part of the bar starts. A range with zero inside it (a rotation, an
    /// offset, exposure) fills from zero, so the bar shows the value's sign at a glance; any
    /// other fills from the left end. (Fill from the middle: an idea from CompactSlider,
    /// https://github.com/buh/CompactSlider.)
    var fillStart: Double {
        guard scale == .linear, range.lowerBound < 0, range.upperBound > 0 else { return 0 }
        return fraction(of: 0)
    }

    /// The bar's two ends in the units the bar is even in: powers of ten on a logarithmic scale,
    /// so 0.01–0.1 gets as much travel as 1–10; square roots on a curved one; on a reciprocal
    /// one 1 / value, which runs downwards (the left end is the larger number).
    private var ends: (low: Double, high: Double) {
        switch scale {
        case .linear: (range.lowerBound, range.upperBound)
        case .logarithmic: (log10(range.lowerBound), log10(range.upperBound))
        case .curved: (0, pow(range.upperBound, 1 / power))
        case .reciprocal: (1 / range.lowerBound, 1 / range.upperBound)
        }
    }

    // MARK: Dragging

    /// The pointer may stray this far above or below the bar before the drag slows down.
    static let fullSpeedDistance = 24.0
    /// Past that, the speed is 1 / (1 + extra distance / this): a half at 54 points away, a
    /// quarter at 114, never below `slowestSpeed`.
    static let slowingDistance = 30.0
    static let slowestSpeed = 0.05
    /// Holding Option slows a drag this much, wherever the pointer is.
    static let fineKeySpeed = 0.1

    /// How fast the value follows the pointer: 1 on or near the bar, slower the further the
    /// pointer is above or below it, so a touchy value can be set by moving away and then
    /// sideways (as the scrubber in iOS's players does). `fineKey`: Option is held.
    static func speed(distanceAway: Double, fineKey: Bool) -> Double {
        let beyond = max(0, distanceAway - fullSpeedDistance)
        let speed = max(slowestSpeed, 1 / (1 + beyond / slowingDistance))
        return fineKey ? speed * fineKeySpeed : speed
    }

    /// The place on the bar after the pointer moved `points` sideways on a bar `width` wide.
    static func fraction(_ fraction: Double, movedBy points: Double, barWidth width: Double,
                         distanceAway: Double, fineKey: Bool) -> Double {
        guard width > 0 else { return fraction }
        return (fraction + points / width * speed(distanceAway: distanceAway, fineKey: fineKey))
            .clamped(to: 0...1)
    }

    // MARK: Scrubbing (the number tiles, `ScrubField`)

    /// A scrub crosses the whole range in this many points, whatever the tile's width: a tile
    /// is too narrow (about 85 points, three across) to be its own ruler.
    static let scrubDistance = 200.0
    /// One arrow-key press moves a value without steps this share of the bar.
    static let nudgeShare = 0.01
    /// And never less than this, the last decimal a number box shows: on a curved bar the first
    /// hundredth from zero is a ten-thousandth of the top, which would change the value unseen.
    static let smallestNudge = 0.001

    /// The place in the range after a scrub moved `points` sideways. `fineKey`: Option is held.
    /// `distance`: the points that cross the whole range, for a tile with a speed of its own.
    static func fraction(_ fraction: Double, scrubbedBy points: Double, fineKey: Bool,
                         distance: Double = scrubDistance) -> Double {
        (fraction + points / distance * (fineKey ? fineKeySpeed : 1)).clamped(to: 0...1)
    }

    /// The place a scrub is at once its undo step opens. The scrub read its `start` from the
    /// value at the press and has moved to `fraction` since; `landed` is where the value sits
    /// now. The two differ when a number typed in another box landed in between and moved this
    /// tile's own value (the two Split tiles show one setting; Sphere's Outer pushes Inner):
    /// the scrub then goes on from the landed value, keeping what the pointer has moved, and
    /// doesn't write the older value back over the typed one.
    static func fraction(_ fraction: Double, startedAt start: Double, landedAt landed: Double) -> Double {
        (landed + (fraction - start)).clamped(to: 0...1)
    }

    /// The points a scrub takes to cross the whole range when one point is to move the value
    /// by `perPoint`. On a straight bar that is an amount (0.5: half a unit a point). On a
    /// logarithmic one it is a share of the value (0.01: one percent a point), so the scrub is
    /// as fine at 0.05 as at 500 (step 71-3, Fog Distance). On a curved bar a point has no one
    /// amount.
    func scrubDistance(perPoint: Double) -> Double {
        precondition(scale != .curved && scale != .reciprocal, "a scrub by an amount per point needs a straight or logarithmic bar")
        precondition(perPoint > 0, "a scrub's amount per point must be above zero")
        if scale == .logarithmic {
            return log(range.upperBound / range.lowerBound) / log(1 + perPoint)
        }
        return (range.upperBound - range.lowerBound) / perPoint
    }

    /// `value` after `presses` arrow-key presses (negative: down; 10 with Shift, 0.1 with
    /// Option). A stepped value moves whole steps, at least one. Any other moves along the bar,
    /// so a curved or logarithmic one is nudged finely where the bar is fine, but by no less
    /// than `smallestNudge`. A value past the bar's end (typed: the box may allow more) stays
    /// where it is at a press further out. `amount`: what one press moves the value by, for a
    /// tile with a nudge of its own, in place of the share of the bar; on a logarithmic bar it
    /// is a share of the value, as in `scrubDistance(perPoint:)`.
    func nudged(_ value: Double, by presses: Double, amount: Double? = nil) -> Double {
        if let amount {
            // Past the bar's end a press further out leaves the value alone, as below.
            if presses > 0 ? value >= range.upperBound : value <= range.lowerBound { return value }
            if scale == .logarithmic { return (value * pow(1 + amount, presses)).clamped(to: range) }
            return (value + presses * amount).clamped(to: range)
        }
        if let step {
            let steps = presses.magnitude < 1 ? (presses < 0 ? -1 : 1) : presses.rounded()
            return (((value / step).rounded() + steps) * step).clamped(to: range)
        }
        let at = fraction(of: value)
        let moved = (at + presses * Self.nudgeShare).clamped(to: 0...1)
        guard moved != at else { return value }
        let nudged = self.value(at: moved)
        guard abs(nudged - value) < Self.smallestNudge else { return nudged }
        return (value + (presses < 0 ? -Self.smallestNudge : Self.smallestNudge)).clamped(to: range)
    }

    /// Whether `value` differs meaningfully from `defaultValue` (beyond floating-point noise),
    /// driving the subtle modified dot on non-default inspector sliders.
    static func isModified(_ value: Double, from defaultValue: Double?) -> Bool {
        guard let defaultValue else { return false }
        return abs(value - defaultValue) > 1e-6
    }
}
