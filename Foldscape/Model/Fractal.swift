/// The fractal's settings: the Menger-style KIFS in `Shaders/DistanceEstimate.h`.
/// Step 4 grows this into the editable fold stack.
///
/// The defaults are the values in reference/shadertoy/kifs_preview.glsl, so the default
/// scene is the reference's shape. Angles are in degrees, like the camera's.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Fractal: Codable, Equatable {
    /// How many times the folds are applied. Each one adds a level of detail.
    var iterations = 11
    /// How much each iteration enlarges the shape. Above 1, or the shape isn't a fractal.
    var scale: Double = 2
    /// The point each iteration scales about. Off-centre is what makes the shape uneven.
    var centre = SIMD3<Double>(1, 1.08, 0.94)
    /// The small twist after the folds: about the z axis, then about the x axis.
    /// The reference uses 0.20 and 0.12 radians.
    var rotationAboutZ: Double = 0.20 * 180 / .pi
    var rotationAboutX: Double = 0.12 * 180 / .pi

    /// 0 is the bare final shape. Past 20 the detail is far below a pixel at any useful distance.
    static let iterationRange: ClosedRange<Int> = 0...20
    /// Below about 1.1 the shape is a featureless blob; above 3 a scattering of specks.
    static let scaleRange: ClosedRange<Double> = 1.1...3
    static let centreRange: ClosedRange<Double> = -2...2
    static let rotationRange: ClosedRange<Double> = -180...180
}
