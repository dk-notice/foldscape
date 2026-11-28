import simd

/// A rotation followed by a shift, applied to the point once per iteration: before the folds
/// (the pre-transform) or after them (the post-transform).
///
/// The rotation is three angles in degrees, applied about z first, then y, then x. That order
/// keeps step 2's twist (about z, then about x) as the post-transform with y = 0.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct FractalTransform: Codable, Equatable {
    /// Degrees about the x, y and z axes.
    var rotation = SIMD3<Double>(0, 0, 0)
    var translation = SIMD3<Double>(0, 0, 0)

    static let rotationRange: ClosedRange<Double> = -180...180
    /// The bounding ball grows with the shift (see `boundingRadius` in DistanceEstimate.h),
    /// so a big shift means slower marching; ±2 is already far outside the useful shapes.
    static let translationRange: ClosedRange<Double> = -2...2
}
