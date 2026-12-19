/// The fractal's settings: the editable KIFS fold stack in `Shaders/DistanceEstimate.h`.
/// One iteration is: pre-transform (its rotation grown by `rotationStep` each iteration), fold
/// through each plane in turn (optionally a second time, after `shiftBetweenFolds`),
/// box fold and sphere fold (step 47a, both optional), post-transform, scale about the centre.
/// After the last iteration the point is measured against the base shape.
///
/// The defaults are the Fractal Dodecahedron preset's shape (step 17b): icosahedral planes, the
/// centre on a dodecahedron vertex. Until then they were the reference shader's shape
/// (reference/shadertoy/kifs_preview.glsl), which stays as the octahedral planes
/// (`FoldPlane.mengerStyle`). Angles are in degrees, like the camera's.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Fractal: Codable, Equatable {
    /// How many times the iteration is applied. Each one adds a level of detail.
    var iterations = 12
    /// The mirrors, applied in order. Order matters: each fold sees the previous one's result.
    var planes = Symmetry.icosahedral.planes
    /// How many times each iteration runs through the planes, stopping early once a pass
    /// mirrors nothing. 1 is enough when the planes sort every point into one wedge in a
    /// single pass (octahedral and tetrahedral `Symmetry`); icosahedral needs up to 5
    /// (docs/math.md, "Symmetry").
    var foldPasses = Symmetry.icosahedral.foldPasses
    var preTransform = FractalTransform()
    /// Added to the pre-transform's angles once more each iteration: iteration i (from 0) turns
    /// by pre-rotation + i × step. The folded megastructure's growing twist. Degrees.
    var rotationStep = SIMD3<Double>(0, 0, 0)
    /// Fold through the planes a second time in each iteration, after shifting by
    /// `shiftBetweenFolds`: the megastructure's abs → shift → abs → shift.
    var foldsTwice = false
    var shiftBetweenFolds = SIMD3<Double>(0, 0, 0)
    var postTransform = FractalTransform()
    /// How much each iteration enlarges the shape. 1 copies the shape without shrinking (with
    /// shifts, the megastructure's repeated pieces); above about 1.1 it's a fractal.
    var scale: Double = 2.75
    /// The point each iteration scales about. Off-centre is what makes the shape uneven. The
    /// default, (1/φ, 0, φ), points at a dodecahedron vertex, length √3 (`Symmetry`).
    var centre = SIMD3<Double>(1 / Symmetry.phi, 0, Symmetry.phi)
    /// What the fractal is carved from. The default is a box of half-side 0.45.
    var shape = BaseShape(size: 0.45)
    /// Part-way from `shape` towards a second shape: only the mixer's blend makes one, when the
    /// two ends' shape kinds (or cut axes) differ (step 12b); Keep Mix keeps it, and files save
    /// it (nothing is written without one). Choosing another Shape in the inspector, or Reset, ends it.
    /// nil is no morph.
    var shapeMorph: ShapeMorph?
    /// The box fold (step 47a): after the planes in every iteration, each coordinate beyond
    /// ±`boxFoldLimit` is mirrored at that face, as if a cube had mirrors for faces (the
    /// Mandelbox's first fold).
    var boxFold = false
    var boxFoldLimit: Double = 1
    /// The sphere fold (step 47a): after the box fold, space inside `sphereOuterRadius` is
    /// turned inside out about that sphere; inside `sphereInnerRadius` it is scaled by a constant
    /// instead. Rounds and hollows the shape (the Mandelbox's second fold). The defaults are the
    /// Mandelbox's own 1 and 0.5.
    var sphereFold = false
    var sphereInnerRadius: Double = 0.5
    var sphereOuterRadius: Double = 1
    /// Rounds the sharp V-creases where mirror fold planes meet (step 53). 0 keeps exact hard
    /// mirror folds; higher values soften creases into organic curves.
    var foldSmoothness: Double = 0
    /// Optional post-iteration Slice or Sphere cavity cutout in fractal space (step 54). Off by
    /// default so uncut shapes stay bit-identical.
    var cutout = Cutout()
    /// Optional 4D KIFS extension and 3D hyperplane slice (step 55). Off by default so 3D scenes
    /// stay bit-identical and compile without 4D code.
    var slice4D = Slice4D()

    /// 0 is the bare final shape. Past 20 the detail is far below a pixel at any useful distance.
    static let iterationRange: ClosedRange<Int> = 0...20
    /// The plane count is a function constant: one compiled pipeline per count (and per
    /// iteration count). Fewer than 2 folds gives little kaleidoscope. The 7 must match
    /// `MaxFoldPlanes` in SharedTypes.h (a test checks; the model doesn't read GPU headers).
    static let planeCountRange: ClosedRange<Int> = 2...7
    /// 5 passes through the 3 icosahedral mirrors reach every point (the group's longest
    /// chain of mirrorings is 15). Must match `MaxFoldPasses` in SharedTypes.h.
    static let foldPassRange: ClosedRange<Int> = 1...5
    /// 1 makes copies (the bounding radius has its own formula there, DistanceEstimate.h).
    /// Above 3 the shape is a scattering of specks.
    static let scaleRange: ClosedRange<Double> = 1...3
    static let centreRange: ClosedRange<Double> = -2...2
    /// The sliders cover the twists that keep a shape readable; boxes take any angle.
    static let rotationStepRange: ClosedRange<Double> = -180...180
    /// Below about 0.05 the box fold leaves nothing but specks; past 4 it no longer reaches
    /// any point near the shape.
    static let boxFoldLimitRange: ClosedRange<Double> = 0.05...4
    /// Both radii. The inner one is kept no bigger than the outer.
    static let sphereRadiusRange: ClosedRange<Double> = 0...4
    /// 0 is sharp mirror creases; past 2 the shape is already rounded into a soft mass.
    static let foldSmoothnessRange: ClosedRange<Double> = 0...2
}

// MARK: Loading

nonisolated extension Fractal {
    /// A field missing from a saved file keeps its default, so older files still open.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Fractal()
        iterations = try c.decodeIfPresent(Int.self, forKey: .iterations) ?? d.iterations
        // Files from before step 11a have no fold passes: one pass through their own planes. Only a
        // file with no planes either takes today's planes and the passes they need.
        let filePlanes = try c.decodeIfPresent([FoldPlane].self, forKey: .planes)
        planes = filePlanes ?? d.planes
        foldPasses = try c.decodeIfPresent(Int.self, forKey: .foldPasses) ?? (filePlanes == nil ? d.foldPasses : 1)
        preTransform = try c.decodeIfPresent(FractalTransform.self, forKey: .preTransform) ?? d.preTransform
        rotationStep = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .rotationStep) ?? d.rotationStep
        foldsTwice = try c.decodeIfPresent(Bool.self, forKey: .foldsTwice) ?? d.foldsTwice
        shiftBetweenFolds = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .shiftBetweenFolds) ?? d.shiftBetweenFolds
        postTransform = try c.decodeIfPresent(FractalTransform.self, forKey: .postTransform) ?? d.postTransform
        scale = try c.decodeIfPresent(Double.self, forKey: .scale) ?? d.scale
        centre = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .centre) ?? d.centre
        if let saved = try c.decodeIfPresent(BaseShape.self, forKey: .shape) {
            shape = saved
        } else {
            // Files from before step 11b: a box with only a size.
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            shape.size = try legacy.decodeIfPresent(Double.self, forKey: .shapeSize) ?? d.shape.size
        }
        // A damaged morph is dropped rather than refusing the file: the first shape still draws.
        shapeMorph = (try? c.decodeIfPresent(ShapeMorph.self, forKey: .shapeMorph)) ?? nil
        boxFold = try c.decodeIfPresent(Bool.self, forKey: .boxFold) ?? d.boxFold
        boxFoldLimit = try c.decodeIfPresent(Double.self, forKey: .boxFoldLimit) ?? d.boxFoldLimit
        sphereFold = try c.decodeIfPresent(Bool.self, forKey: .sphereFold) ?? d.sphereFold
        sphereInnerRadius = try c.decodeIfPresent(Double.self, forKey: .sphereInnerRadius) ?? d.sphereInnerRadius
        sphereOuterRadius = try c.decodeIfPresent(Double.self, forKey: .sphereOuterRadius) ?? d.sphereOuterRadius
        foldSmoothness = try c.decodeIfPresent(Double.self, forKey: .foldSmoothness) ?? d.foldSmoothness
        cutout = try c.decodeIfPresent(Cutout.self, forKey: .cutout) ?? d.cutout
        slice4D = try c.decodeIfPresent(Slice4D.self, forKey: .slice4D) ?? d.slice4D
    }

    private enum LegacyKeys: String, CodingKey {
        case shapeSize
    }

    /// The fractal with every value inside what the renderer handles: negative iterations
    /// would crash building the pipeline, scale < 1 breaks the distance estimate and the
    /// bounding ball, more than 7 planes don't fit the GPU struct. Planes are rescaled to
    /// unit length; too few are topped up from the octahedral planes (`FoldPlane.mengerStyle`).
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
        fractal.rotationStep = rotationStep.clampedComponents(to: Self.rotationStepRange)
        fractal.shiftBetweenFolds = shiftBetweenFolds.clampedComponents(to: FractalTransform.translationRange)
        fractal.postTransform = postTransform.clamped()
        fractal.scale = scale.clamped(to: Self.scaleRange)
        fractal.centre = centre.clampedComponents(to: Self.centreRange)
        fractal.shape = shape.clamped()
        fractal.boxFoldLimit = boxFoldLimit.clamped(to: Self.boxFoldLimitRange)
        fractal.sphereOuterRadius = sphereOuterRadius.clamped(to: Self.sphereRadiusRange)
        fractal.sphereInnerRadius = min(sphereInnerRadius.clamped(to: Self.sphereRadiusRange), fractal.sphereOuterRadius)
        fractal.foldSmoothness = foldSmoothness.clamped(to: Self.foldSmoothnessRange)
        fractal.cutout = cutout.clamped()
        fractal.slice4D = slice4D.clamped()
        // A morph exists only strictly between its ends: at 0 it is just the shape, at 1 the other.
        if let morph = shapeMorph {
            fractal.shapeMorph = nil
            if morph.amount >= 1 {
                fractal.shape = morph.shape.clamped()
            } else if morph.amount > 0 {
                var kept = morph
                kept.shape = morph.shape.clamped()
                fractal.shapeMorph = kept
            }
        }
        return fractal
    }

    /// Conservative bounding-ball radius around the origin in fractal space, matching
    /// `boundingRadius()` in `Shaders/DistanceEstimate.h`. Used by `Cutout` blending and
    /// Scoop Front so the CPU stays in step with the shader without a GPU round trip.
    var estimatedBoundingRadius: Double {
        func baseReach(_ s: BaseShape) -> Double {
            let a = s.size, h = s.thickness
            switch s.kind {
            case .box, .bevelledBox: return 1.8 * a
            case .cylinder: return 1.04 * (a * a + h * h).squareRoot()
            case .ring: return 1.04 * (a + h)
            case .slab: return 1.04 * (2 * a * a + h * h).squareRoot()
            }
        }
        func reachOf(_ s: BaseShape) -> Double {
            let r3 = baseReach(s)
            guard slice4D.isEnabled else { return r3 }
            let w = 1.04 * s.size
            return (r3 * r3 + w * w).squareRoot()
        }
        var reach = reachOf(shape)
        if let morph = shapeMorph, morph.amount > 0 {
            reach = max(reach, reachOf(morph.shape))
        }
        var shift = simd_length(preTransform.translation) + simd_length(postTransform.translation)
        if foldsTwice { shift += simd_length(shiftBetweenFolds) }
        var foldShift = 0.0
        for plane in planes {
            foldShift += 2 * max(0, -plane.offset)
        }
        if foldSmoothness > 0 {
            foldShift += Double(planes.count) * (foldSmoothness / 3)
        }
        if foldShift > 0 {
            let passes = Double(max(foldPasses, 1))
            let foldCalls: Double = slice4D.isEnabled ? (foldsTwice ? 4 : 3) : (foldsTwice ? 2 : 1)
            shift += foldShift * passes * foldCalls
        }
        if slice4D.isEnabled, foldSmoothness > 0 {
            shift += 2 * (foldSmoothness / 3)
        }
        if boxFold {
            shift += (slice4D.isEnabled ? 4.0 : 2 * 3.0.squareRoot()) * boxFoldLimit
        }
        let c = slice4D.isEnabled
            ? simd_length(SIMD4(centre.x, centre.y, centre.z, slice4D.centreW))
            : simd_length(centre)
        let s = max(scale, 1)
        if s >= 1.1 {
            let spread = c + shift * s / (s - 1)
            return max(reach, 1.03 * spread)
        }
        var r = reach
        for _ in 0..<max(iterations, 0) { r = (r + (s - 1) * c) / s + shift }
        return 1.03 * r
    }
}
