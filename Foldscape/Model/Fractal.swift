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
    /// `shiftBetweenFolds` (and turning by `rotateBetweenFolds`): the megastructure's
    /// abs → shift → abs → shift, or (when `midFoldSplit > 0`) splitting the plane list into two
    /// subsets with a full rotation + shift sitting right between them (step 59).
    var foldsTwice = false
    var shiftBetweenFolds = SIMD3<Double>(0, 0, 0)
    /// Rotation (degrees, applied z → y → x) placed between the two fold passes or subsets when
    /// `foldsTwice` is on (step 59).
    var rotateBetweenFolds = SIMD3<Double>(0, 0, 0)
    /// Where the mid-fold transform sits when `foldsTwice` is on (step 59): 0 repeats the whole
    /// plane list (`0..<N` → transform → `0..<N`, exact `Fold twice`); `1..<planes.count` splits
    /// the mirrors into `0..<midFoldSplit` → transform → `midFoldSplit..<N`.
    var midFoldSplit = 0
    /// Conditional-Z Menger fold (Knighty's Menger3, step 59): mirror-reflects `z` across the
    /// scaled split plane `-mengerOffset · (scale − 1) · centre.z` after scaling so cube, bone,
    /// and cross-cut lattice structures stay continuous and 1-Lipschitz under any rotation or symmetry.
    var mengerFold = false
    /// Where the Menger Z-mirror sits along `(scale − 1) · centre.z` (`0…1`, default `0.5` for
    /// the exact canonical Menger sponge). Lower widens windows/ribs; higher thickens beams.
    var mengerOffset: Double = 0.5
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
    /// Optional two-stage per-iteration fold & scale schedule (hybrid KIFS, step 59). Off by
    /// default so existing scenes stay bit-identical and compile without schedule code.
    var schedule = IterationSchedule()
    /// Optional pre-iteration space warps: off-center sphere inversion, global twist/bend, and
    /// infinite spatial mirroring or periodic tiling (step 60). Off by default.
    var warp = SpaceWarp()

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
    /// Keeps `|1 − 2·k| ≤ 1`, so the Menger Z-mirror never expands the bounding ball.
    static let mengerOffsetRange: ClosedRange<Double> = 0...1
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
        rotationStep = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .rotationStep) ?? d.rotationStep
        foldsTwice = try c.decodeIfPresent(Bool.self, forKey: .foldsTwice) ?? d.foldsTwice
        shiftBetweenFolds = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .shiftBetweenFolds) ?? d.shiftBetweenFolds
        rotateBetweenFolds = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .rotateBetweenFolds) ?? d.rotateBetweenFolds
        midFoldSplit = try c.decodeIfPresent(Int.self, forKey: .midFoldSplit) ?? d.midFoldSplit
        mengerFold = try c.decodeIfPresent(Bool.self, forKey: .mengerFold) ?? d.mengerFold
        mengerOffset = try c.decodeIfPresent(Double.self, forKey: .mengerOffset) ?? d.mengerOffset
        postTransform = try c.decodeIfPresent(FractalTransform.self, forKey: .postTransform) ?? d.postTransform
        scale = try c.decodeIfPresent(Double.self, forKey: .scale) ?? d.scale
        centre = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .centre) ?? d.centre
        shape = try c.decodeIfPresent(BaseShape.self, forKey: .shape) ?? d.shape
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
        schedule = try c.decodeIfPresent(IterationSchedule.self, forKey: .schedule) ?? d.schedule
        warp = try c.decodeIfPresent(SpaceWarp.self, forKey: .warp) ?? d.warp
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
        fractal.rotateBetweenFolds = rotateBetweenFolds.clampedComponents(to: FractalTransform.rotationRange)
        fractal.midFoldSplit = midFoldSplit.clamped(to: 0...max(fractal.planes.count - 1, 0))
        fractal.mengerOffset = mengerOffset.isFinite ? mengerOffset.clamped(to: Self.mengerOffsetRange) : 0.5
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
        fractal.schedule = schedule.clamped()
        fractal.warp = warp.clamped()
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

    /// Conservative bounding-ball radius of the core unwarped fractal in fractal space, sent to the
    /// GPU as `FractalUniforms.unwarpedBoundingRadius`.
    var unwarpedEstimatedBoundingRadius: Double {
        func baseReach(_ s: BaseShape) -> Double {
            let a = s.size, h = s.thickness
            switch s.kind {
            case .box, .bevelledBox: return 1.8 * a
            case .cylinder: return 1.04 * (a * a + h * h).squareRoot()
            case .ring: return 1.04 * (a + h)
            case .sphere: return 1.04 * a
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
        let commonShift = simd_length(preTransform.translation) + simd_length(postTransform.translation)
        var mainShift = commonShift
        let repeatsAll = foldsTwice && midFoldSplit <= 0
        if foldsTwice { mainShift += simd_length(shiftBetweenFolds) }
        var foldShift = 0.0
        let activePlanes = planes.prefix(Self.planeCountRange.upperBound)
        for plane in activePlanes {
            foldShift += 2 * max(0, -plane.offset)
        }
        if foldSmoothness > 0 {
            foldShift += Double(activePlanes.count) * (foldSmoothness / 3)
        }
        if foldShift > 0 {
            let passes = Double(foldPasses.clamped(to: Self.foldPassRange))
            let foldCalls: Double = slice4D.isEnabled ? (repeatsAll ? 4 : 3) : (repeatsAll ? 2 : 1)
            mainShift += foldShift * passes * foldCalls
        }
        if slice4D.isEnabled, foldSmoothness > 0 {
            mainShift += 2 * (foldSmoothness / 3)
        }
        if mengerFold, foldSmoothness > 0 {
            mainShift += foldSmoothness / 3
        }
        if boxFold {
            mainShift += (slice4D.isEnabled ? 4.0 : 2 * 3.0.squareRoot()) * boxFoldLimit
        }
        let cMain = slice4D.isEnabled
            ? simd_length(SIMD4(centre.x, centre.y, centre.z, slice4D.centreW))
            : simd_length(centre)
        let activeIterations = iterations.clamped(to: Self.iterationRange)
        if schedule.isEnabled {
            var detailShift = commonShift
            if schedule.fold == .same {
                if foldsTwice { detailShift += simd_length(shiftBetweenFolds) }
                if foldShift > 0 {
                    let passes = Double(foldPasses.clamped(to: Self.foldPassRange))
                    let foldCalls: Double = slice4D.isEnabled ? (repeatsAll ? 4 : 3) : (repeatsAll ? 2 : 1)
                    detailShift += foldShift * passes * foldCalls
                }
            } else if foldSmoothness > 0 {
                let detailPlanes = schedule.fold.planes
                let detailPasses = Double(schedule.fold.foldPasses)
                let foldCalls: Double = slice4D.isEnabled ? 3 : 1
                detailShift += Double(detailPlanes.count) * (foldSmoothness / 3) * detailPasses * foldCalls
            }
            if slice4D.isEnabled, foldSmoothness > 0 {
                detailShift += 2 * (foldSmoothness / 3)
            }
            if schedule.mengerFold, foldSmoothness > 0 {
                detailShift += foldSmoothness / 3
            }
            if schedule.boxFold {
                detailShift += (slice4D.isEnabled ? 4.0 : 2 * 3.0.squareRoot()) * boxFoldLimit
            }
            let cDetail = slice4D.isEnabled
                ? simd_length(SIMD4(schedule.centre.x, schedule.centre.y, schedule.centre.z, slice4D.centreW))
                : simd_length(schedule.centre)
            let sMain = max(scale, 1), sDetail = max(schedule.scale, 1)
            let startIter = schedule.startIteration.clamped(to: IterationSchedule.startIterationRange)
            var r = reach
            for i in stride(from: activeIterations - 1, through: 0, by: -1) {
                let useDetail = i >= startIter
                let s = useDetail ? sDetail : sMain
                let c = useDetail ? cDetail : cMain
                let t = useDetail ? detailShift : mainShift
                r = (r + (s - 1) * c) / s + t
            }
            return max(reach, 1.03 * r)
        }
        let s = max(scale, 1)
        if s >= 1.1 {
            let spread = cMain + mainShift * s / (s - 1)
            return max(reach, 1.03 * spread)
        }
        var r = reach
        for _ in 0..<activeIterations { r = (r + (s - 1) * cMain) / s + mainShift }
        return 1.03 * r
    }

    /// True when the warped shape has no tight finite bounding sphere (infinite tiling, or an
    /// off-center sphere inversion whose center sits inside or close to the unwarped bounding ball).
    var isUnbounded: Bool {
        if warp.isTiled { return true }
        guard warp.inversionEnabled else { return false }
        let b = unwarpedEstimatedBoundingRadius
        let cLen = simd_length(warp.inversionCenter)
        if cLen <= b + 0.05 { return true }
        let invR = max(warp.inversionRadius, 1e-4)
        let invBound = cLen + (invR * invR) / (cLen - b)
        return 1.03 * invBound > warp.maxMarchDistance
    }

    /// How far from the origin a Slice cutout must sit to remove nothing in view: just outside the
    /// bounding ball, or, for a shape without end (whose radius is one copy's), past what a ray
    /// can reach from a camera up to one march distance away. (From farther off the shape's middle
    /// is itself out of reach.)
    var sliceClearance: Double {
        isUnbounded ? 2 * warp.maxMarchDistance : estimatedBoundingRadius + 0.05
    }

    /// Conservative bounding-ball radius around the origin in fractal space, sent to the GPU in
    /// `FractalUniforms` and used by `Cutout` blending and Scoop Front so CPU and GPU share one source of truth.
    var estimatedBoundingRadius: Double {
        let b = unwarpedEstimatedBoundingRadius
        guard warp.inversionEnabled, !warp.isTiled else { return b }
        let cLen = simd_length(warp.inversionCenter)
        guard cLen > b + 0.05 else { return b }
        let invR = max(warp.inversionRadius, 1e-4)
        let invBound = 1.03 * (cLen + (invR * invR) / (cLen - b))
        return invBound <= warp.maxMarchDistance ? invBound : b
    }
}

nonisolated extension Fractal {
    /// Swaps plane `index` with its neighbour: `step` is −1 (the one before) or 1 (the one after).
    /// Order matters: each fold sees the result of the one before. Nothing else moves: Split
    /// After counts planes, so it stays, and now divides the list in its new order. Past either
    /// end of the list, nothing happens.
    mutating func movePlane(at index: Int, by step: Int) {
        let target = index + step.signum()
        guard planes.indices.contains(index), planes.indices.contains(target) else { return }
        planes.swapAt(index, target)
    }
}
