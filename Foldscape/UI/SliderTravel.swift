import Foundation

/// The arithmetic of one inspector slider: where a value sits along the bar (a fraction, 0 at the
/// left end and 1 at the right), which value a place on the bar means, where the filled part
/// starts, and how far a drag moves it. No views here, so `SliderTravelTests` can check it.
nonisolated struct SliderTravel: Equatable {
    enum Scale { case linear, logarithmic }

    let range: ClosedRange<Double>
    let scale: Scale
    /// Values snap to whole multiples of this (Iterations: 1). Nil: any value.
    let step: Double?

    init(range: ClosedRange<Double>, scale: Scale = .linear, step: Double? = nil) {
        // log10 of zero or less has no place on the bar.
        precondition(scale == .linear || range.lowerBound > 0, "a logarithmic slider's range must be above zero")
        self.range = range
        self.scale = scale
        self.step = step
    }

    /// Where `value` sits along the bar. A value past the range (typed into the box, which may
    /// allow more) pins the bar at that end.
    func fraction(of value: Double) -> Double {
        let (low, high) = ends
        guard high > low else { return 0 }
        let along = scale == .logarithmic ? log10(max(value, range.lowerBound)) : value
        return ((along - low) / (high - low)).clamped(to: 0...1)
    }

    /// The value at a place on the bar.
    func value(at fraction: Double) -> Double {
        let (low, high) = ends
        let along = low + (high - low) * fraction.clamped(to: 0...1)
        let value = scale == .logarithmic ? pow(10, along) : along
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
    /// so 0.01–0.1 gets as much travel as 1–10.
    private var ends: (low: Double, high: Double) {
        switch scale {
        case .linear: (range.lowerBound, range.upperBound)
        case .logarithmic: (log10(range.lowerBound), log10(range.upperBound))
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
}
