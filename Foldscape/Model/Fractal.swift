/// The fractal's settings: the editable KIFS fold stack in `Shaders/DistanceEstimate.h`.
/// One iteration is: pre-transform, fold through each plane in turn, post-transform, scale
/// about the centre. After the last iteration the point is measured against a box.
///
/// The defaults are the values in reference/shadertoy/kifs_preview.glsl, so the default
/// scene is the reference's shape. Angles are in degrees, like the camera's.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Fractal: Codable, Equatable {
    /// How many times the iteration is applied. Each one adds a level of detail.
    var iterations = 11
    /// The mirrors, applied in order. Order matters: each fold sees the previous one's result.
    var planes = FoldPlane.mengerStyle
    /// How many times each iteration runs through the planes, stopping early once a pass
    /// mirrors nothing. 1 is enough when the planes sort every point into one wedge in a
    /// single pass (octahedral and tetrahedral `Symmetry`); icosahedral needs up to 5
    /// (docs/math.md, "Symmetry").
    var foldPasses = 1
    var preTransform = FractalTransform()
    /// The reference's small twist after the folds: 0.20 rad about z, then 0.12 rad about x.
    var postTransform = FractalTransform(rotation: [0.12 * 180 / .pi, 0, 0.20 * 180 / .pi])
    /// How much each iteration enlarges the shape. Above 1, or the shape isn't a fractal.
    var scale: Double = 2
    /// The point each iteration scales about. Off-centre is what makes the shape uneven.
    var centre = SIMD3<Double>(1, 1.08, 0.94)
    /// Half the side of the box the fractal is carved from (the reference's box is 1).
    var shapeSize: Double = 1

    /// 0 is the bare final shape. Past 20 the detail is far below a pixel at any useful distance.
    static let iterationRange: ClosedRange<Int> = 0...20
    /// The plane count is a function constant: one compiled pipeline per count (and per
    /// iteration count). Fewer than 2 folds gives little kaleidoscope. The 7 must match
    /// `MaxFoldPlanes` in SharedTypes.h (a test checks; the model doesn't read GPU headers).
    static let planeCountRange: ClosedRange<Int> = 2...7
    /// 5 passes through the 3 icosahedral mirrors reach every point (the group's longest
    /// chain of mirrorings is 15). Must match `MaxFoldPasses` in SharedTypes.h.
    static let foldPassRange: ClosedRange<Int> = 1...5
    /// Below about 1.1 the shape is a featureless blob; above 3 a scattering of specks.
    static let scaleRange: ClosedRange<Double> = 1.1...3
    static let centreRange: ClosedRange<Double> = -2...2
    static let shapeSizeRange: ClosedRange<Double> = 0.1...2
}

// MARK: Loading

nonisolated extension Fractal {
    /// A field missing from a saved file keeps its default, so older files still open.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Fractal()
        iterations = try c.decodeIfPresent(Int.self, forKey: .iterations) ?? d.iterations
        planes = try c.decodeIfPresent([FoldPlane].self, forKey: .planes) ?? d.planes
        foldPasses = try c.decodeIfPresent(Int.self, forKey: .foldPasses) ?? d.foldPasses
        preTransform = try c.decodeIfPresent(FractalTransform.self, forKey: .preTransform) ?? d.preTransform
        postTransform = try c.decodeIfPresent(FractalTransform.self, forKey: .postTransform) ?? d.postTransform
        scale = try c.decodeIfPresent(Double.self, forKey: .scale) ?? d.scale
        centre = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .centre) ?? d.centre
        shapeSize = try c.decodeIfPresent(Double.self, forKey: .shapeSize) ?? d.shapeSize
    }

    /// The fractal with every value inside what the renderer handles: negative iterations
    /// would crash building the pipeline, scale ≤ 1 breaks the distance estimate and the
    /// bounding ball, more than 7 planes don't fit the GPU struct. Planes are rescaled to
    /// unit length; too few are topped up from the defaults.
    func clamped() -> Fractal {
        var fractal = self
        fractal.iterations = iterations.clamped(to: Self.iterationRange)
        var planes = Array(self.planes.prefix(Self.planeCountRange.upperBound)).map { $0.normalized() }
        while planes.count < Self.planeCountRange.lowerBound {
            planes.append(FoldPlane.mengerStyle[planes.count])
        }
        fractal.planes = planes
        fractal.foldPasses = foldPasses.clamped(to: Self.foldPassRange)
        fractal.preTransform = preTransform.clamped()
        fractal.postTransform = postTransform.clamped()
        fractal.scale = scale.clamped(to: Self.scaleRange)
        fractal.centre = centre.clampedComponents(to: Self.centreRange)
        fractal.shapeSize = shapeSize.clamped(to: Self.shapeSizeRange)
        return fractal
    }
}
