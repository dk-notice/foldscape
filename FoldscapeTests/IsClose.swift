import simd

/// Two points or directions the same up to rounding: CPU math in `Double` lands within 1e-9.
nonisolated func isClose(_ a: SIMD3<Double>, _ b: SIMD3<Double>, within tolerance: Double = 1e-9) -> Bool {
    simd_distance(a, b) < tolerance
}
