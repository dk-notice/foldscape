nonisolated extension Comparable {
    /// The value, pulled back inside `range` if it lies outside (or `range.lowerBound` if
    /// unordered, such as a floating-point `NaN`).
    func clamped(to range: ClosedRange<Self>) -> Self {
        if self >= range.lowerBound {
            return self <= range.upperBound ? self : range.upperBound
        }
        return range.lowerBound
    }
}

nonisolated extension SIMD3 where Scalar == Double {
    func clampedComponents(to range: ClosedRange<Double>) -> SIMD3<Double> {
        SIMD3(x.clamped(to: range), y.clamped(to: range), z.clamped(to: range))
    }
}
