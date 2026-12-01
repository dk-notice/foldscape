nonisolated extension Comparable {
    /// The value, pulled back inside `range` if it lies outside.
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

nonisolated extension SIMD3 where Scalar == Double {
    func clampedComponents(to range: ClosedRange<Double>) -> SIMD3<Double> {
        SIMD3(x.clamped(to: range), y.clamped(to: range), z.clamped(to: range))
    }
}
