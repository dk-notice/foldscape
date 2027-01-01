import Metal
import simd
import Testing
@testable import Foldscape

/// The marcher steps as far as the distance estimate says, so an estimate bigger than the true
/// distance steps through the surface: holes and specks in the picture. Plane folds, the box fold,
/// turns, shifts and a uniform scale can't do that (docs/math.md, "The distance estimate"). The
/// sphere fold stretches space unevenly, and its running derivative (step 47a) is the standard
/// approximation (Syntopia, "Distance Estimated 3D Fractals VI"), not a bound. These try it from
/// points spread through the bounding ball: a point inside the shape closer than a start's
/// estimate is an overshoot (`SafeDistanceCheck.metal`).
@Suite(.tags(.gpu))
nonisolated struct SafeDistanceTests {
    static let points: [SIMD4<Float>] = {
        var random = SplitMix64(seed: 47)
        return (0..<2048).map { _ in
            SIMD4(Float.random(in: -1...1, using: &random), Float.random(in: -1...1, using: &random),
                  Float.random(in: -1...1, using: &random), 0)
        }
    }()

    /// The shapes people start from: the default shape with each fold, and Mandelbox-like ones.
    static var everyday: [(String, Fractal)] {
        var box = Fractal(), sphere = Fractal(), both = Fractal()
        box.boxFold = true
        sphere.sphereFold = true
        both.boxFold = true
        both.sphereFold = true
        var mandelbox = Fractal.reference
        mandelbox.scale = 2
        mandelbox.centre = [1, 1, 1]
        mandelbox.boxFold = true
        mandelbox.sphereFold = true
        var tight = mandelbox
        tight.sphereInnerRadius = 0
        tight.sphereOuterRadius = 2
        tight.boxFoldLimit = 0.5
        var positiveOffsets = Fractal()
        for i in positiveOffsets.planes.indices { positiveOffsets.planes[i].offset = 0.25 }
        var negativeOffsets = Fractal()
        for i in negativeOffsets.planes.indices { negativeOffsets.planes[i].offset = -0.3 }
        var mixedOffsets = Fractal.reference
        for i in mixedOffsets.planes.indices { mixedOffsets.planes[i].offset = i % 2 == 0 ? 0.35 : -0.2 }
        var smooth = Fractal()
        smooth.foldSmoothness = 0.2
        var smoothOffsets = mixedOffsets
        smoothOffsets.foldSmoothness = 0.35
        var sliced = Fractal()
        sliced.cutout.kind = .slice
        var scooped = Fractal()
        scooped.cutout.kind = .sphere
        var slicedSmooth = smoothOffsets
        slicedSmooth.cutout.kind = .slice
        slicedSmooth.cutout.offset = 0.2
        var slice4DUnfold = Fractal()
        slice4DUnfold.slice4D = Slice4D(isEnabled: true, foldAngle: 60)
        var slice4DTilt = Fractal()
        slice4DTilt.slice4D = Slice4D(isEnabled: true, sliceW: 0.3, xw: 45, yw: 30, zw: 15)
        var slice4DSmooth = Fractal()
        slice4DSmooth.foldSmoothness = 0.25
        slice4DSmooth.slice4D = Slice4D(isEnabled: true, foldAngle: 120)
        var slice4DCutout = Fractal()
        slice4DCutout.slice4D = Slice4D(isEnabled: true, foldAngle: 240)
        slice4DCutout.cutout.kind = .slice
        var menger = Fractal().withSymmetry(.octahedral, centreAt: .vertex)
        menger.scale = 3
        menger.centre = [1, 1, 1]
        menger.shape.size = 1
        menger.mengerFold = true
        var splitMidFold = Fractal().withSymmetry(.octahedral, centreAt: .vertex)
        splitMidFold.foldsTwice = true
        splitMidFold.midFoldSplit = 3
        splitMidFold.rotateBetweenFolds = [18, -12, 8]
        splitMidFold.shiftBetweenFolds = [0.1, -0.05, 0.08]
        var hybrid = Fractal()
        hybrid.schedule = IterationSchedule(isEnabled: true, startIteration: 3, fold: .octahedral,
                                            scale: 2.8, centre: [1, 1, 1], mengerFold: true)
        var hybrid4D = hybrid
        hybrid4D.slice4D = Slice4D(isEnabled: true, foldAngle: 60)
        var inverted = Fractal()
        inverted.warp.inversionEnabled = true
        var invertedClose = Fractal()
        invertedClose.warp.inversionEnabled = true
        invertedClose.warp.inversionCenter = [0.2, -1.1, 0.1]
        invertedClose.warp.inversionRadius = 1.6
        var twistedBent = Fractal()
        twistedBent.warp.twist = 45
        twistedBent.warp.bend = 20
        var mirrored = Fractal()
        mirrored.warp.repeatMode = .mirror
        mirrored.warp.repeatSpacing = [3.0, 3.0, 3.0]
        return [("default", Fractal()), ("box", box), ("sphere", sphere), ("both", both),
                ("mandelbox-like", mandelbox), ("tight", tight),
                ("positive offsets", positiveOffsets), ("negative offsets", negativeOffsets), ("mixed offsets", mixedOffsets),
                ("smooth", smooth), ("smooth + offsets", smoothOffsets),
                ("slice", sliced), ("sphere cutout", scooped), ("slice + smooth", slicedSmooth),
                ("4D unfold", slice4DUnfold), ("4D tilt", slice4DTilt),
                ("4D smooth", slice4DSmooth), ("4D cutout", slice4DCutout),
                ("menger", menger), ("split mid-fold", splitMidFold),
                ("hybrid schedule", hybrid), ("hybrid 4D", hybrid4D),
                ("sphere inversion", inverted), ("interior inversion", invertedClose),
                ("twist + bend", twistedBent), ("mirror repeat", mirrored)]
    }

    /// Shifted fold planes are still exact mirrors, so without a sphere fold random offsets never overshoot.
    @Test func randomPlaneOffsetsNeverOvershoot() throws {
        let gpu = try TestGPU()
        var random = SplitMix64(seed: 49)
        for trial in 0..<30 {
            var fractal = BoundingBallTests.randomFractal(using: &random)
            for i in fractal.planes.indices {
                fractal.planes[i].offset = Double.random(in: FoldPlane.offsetRange, using: &random)
            }
            let nearest = try Self.nearestInside(for: fractal, gpu)
            let overshoots = nearest.count { $0 < 1 }
            #expect(overshoots == 0, "trial \(trial): \(overshoots) starts overshot (min \(nearest.min() ?? 1) ×), settings \(fractal)")
        }
    }


    /// The C² smooth fold is strictly contractive (|dd'/dd| <= 1 everywhere), so without a sphere
    /// fold random smoothness values across the full range never overshoot.
    @Test func randomSmoothFoldingNeverOvershoots() throws {
        let gpu = try TestGPU()
        var random = SplitMix64(seed: 53)
        for trial in 0..<30 {
            var fractal = BoundingBallTests.randomFractal(using: &random)
            fractal.foldSmoothness = Double.random(in: Fractal.foldSmoothnessRange, using: &random)
            if trial % 2 == 0 {
                for i in fractal.planes.indices {
                    fractal.planes[i].offset = Double.random(in: FoldPlane.offsetRange, using: &random)
                }
            }
            let nearest = try Self.nearestInside(for: fractal, gpu)
            let overshoots = nearest.count { $0 < 1 }
            #expect(overshoots == 0, "trial \(trial): \(overshoots) starts overshot (min \(nearest.min() ?? 1) ×), settings \(fractal)")
        }
    }


    /// Post-iteration Slice and Sphere cutouts (`max(d, cut)`) are exact unit-gradient SDFs, so
    /// without a sphere fold random cutouts across the interactive slider ranges never overshoot.
    @Test func randomCutoutsNeverOvershoot() throws {
        let gpu = try TestGPU()
        var random = SplitMix64(seed: 54)
        for trial in 0..<30 {
            var fractal = BoundingBallTests.randomFractal(using: &random)
            fractal.cutout.kind = trial % 2 == 0 ? .slice : .sphere
            fractal.cutout.azimuth = Double.random(in: Cutout.azimuthRange, using: &random)
            fractal.cutout.elevation = Double.random(in: Cutout.elevationRange, using: &random)
            fractal.cutout.offset = Double.random(in: -2...2, using: &random)
            fractal.cutout.center = [
                Double.random(in: -2...2, using: &random),
                Double.random(in: -2...2, using: &random),
                Double.random(in: -2...2, using: &random),
            ]
            fractal.cutout.radius = Double.random(in: 0...2.5, using: &random)
            let nearest = try Self.nearestInside(for: fractal, gpu)
            let overshoots = nearest.count { $0 < 1 }
            #expect(overshoots == 0, "trial \(trial): \(overshoots) starts overshot (min \(nearest.min() ?? 1) ×), settings \(fractal)")
        }
    }


    /// 4D KIFS rotations and mirrors are exact 4D isometries (and smooth 4D mirrors stay strictly
    /// contractive), and a 3D slice distance is a lower bound on the 4D distance, so without a sphere
    /// fold random 4D slices never overshoot.
    @Test func random4DSlicesNeverOvershoot() throws {
        let gpu = try TestGPU()
        var random = SplitMix64(seed: 55)
        for trial in 0..<30 {
            var fractal = BoundingBallTests.randomFractal(using: &random)
            fractal.slice4D = BoundingBallTests.randomSlice(sliceW: Slice4D.sliceWRange, using: &random)
            if trial % 2 == 0 {
                fractal.foldSmoothness = Double.random(in: Fractal.foldSmoothnessRange, using: &random)
            }
            if trial % 3 == 0 {
                for i in fractal.planes.indices {
                    fractal.planes[i].offset = Double.random(in: FoldPlane.offsetRange, using: &random)
                }
            }
            let nearest = try Self.nearestInside(for: fractal, gpu)
            let overshoots = nearest.count { $0 < 1 }
            #expect(overshoots == 0, "trial \(trial): \(overshoots) starts overshot (min \(nearest.min() ?? 1) ×), settings \(fractal)")
        }
    }


    /// The mirror-form Menger Z-fold, interleaved mid-fold rotations/splits, and two-stage hybrid
    /// schedules (tracking the running product of per-iteration scales) are all 1-Lipschitz in both
    /// 3D and 4D, so without a sphere fold random combinations across their full ranges never overshoot.
    @Test func randomMengerMidFoldAndHybridSchedulesNeverOvershoot() throws {
        let gpu = try TestGPU()
        var random = SplitMix64(seed: 59)
        let detailFolds = IterationSchedule.Fold.allCases
        for trial in 0..<30 {
            var fractal = BoundingBallTests.randomFractal(using: &random)
            fractal.mengerFold = trial % 3 != 2
            fractal.mengerOffset = Double.random(in: Fractal.mengerOffsetRange, using: &random)
            if trial % 2 == 0 {
                fractal.foldsTwice = true
                fractal.midFoldSplit = trial % 4 == 0 ? 0 : Int.random(in: 1..<fractal.planes.count, using: &random)
                fractal.rotateBetweenFolds = [
                    Double.random(in: -90...90, using: &random),
                    Double.random(in: -90...90, using: &random),
                    Double.random(in: -90...90, using: &random),
                ]
            }
            if trial % 3 != 0 {
                fractal.schedule = IterationSchedule(
                    isEnabled: true,
                    startIteration: Int.random(in: 1...max(1, fractal.iterations - 1), using: &random),
                    fold: detailFolds[trial % detailFolds.count],
                    scale: Double.random(in: Fractal.scaleRange, using: &random),
                    centre: [
                        Double.random(in: Fractal.centreRange, using: &random),
                        Double.random(in: Fractal.centreRange, using: &random),
                        Double.random(in: Fractal.centreRange, using: &random),
                    ],
                    mengerFold: trial % 2 == 1,
                    boxFold: trial % 5 == 0,
                    sphereFold: false
                )
            }
            if trial % 4 == 1 {
                fractal.foldSmoothness = Double.random(in: Fractal.foldSmoothnessRange, using: &random)
            }
            if trial % 5 == 2 {
                fractal.slice4D = BoundingBallTests.randomSlice(sliceW: -1.5...1.5, using: &random)
            }
            let nearest = try Self.nearestInside(for: fractal, gpu)
            let overshoots = nearest.count { $0 < 1 }
            #expect(overshoots == 0, "trial \(trial): \(overshoots) starts overshot (min \(nearest.min() ?? 1) ×), settings \(fractal)")
        }
    }

    /// Off-center sphere inversion (exact conformal lower bound + empty hole ball), global Twist
    /// & Bend (exact local Lipschitz factor), and seamless Mirror domain repetition (1-Lipschitz
    /// triangle-wave fold at any spacing, even overlapping) must never overshoot on random shapes
    /// without a sphere fold (including combined with 4D Slice, Menger fold, Softness, and Cutout).
    @Test func randomSpaceWarpsNeverOvershoot() throws {
        let gpu = try TestGPU()
        var random = SplitMix64(seed: 60)
        let axes = SpaceWarp.Axis.allCases
        for trial in 0..<30 {
            var fractal = BoundingBallTests.randomFractal(using: &random)
            fractal.warp.warpAxis = axes[trial % axes.count]
            if trial % 3 != 0 {
                fractal.warp.inversionEnabled = true
                fractal.warp.inversionCenter = [
                    Double.random(in: -3...3, using: &random),
                    Double.random(in: -3...3, using: &random),
                    Double.random(in: -3...3, using: &random),
                ]
                fractal.warp.inversionRadius = Double.random(in: 0.4...3.5, using: &random)
            }
            if trial % 2 == 0 {
                fractal.warp.twist = Double.random(in: -120...120, using: &random)
            }
            if trial % 3 != 1 {
                fractal.warp.bend = Double.random(in: -60...60, using: &random)
            }
            if trial % 4 == 0 {
                fractal.warp.repeatMode = .mirror
                fractal.warp.repeatX = trial % 8 == 0
                fractal.warp.repeatY = trial % 12 == 0
                fractal.warp.repeatZ = true
                fractal.warp.repeatSpacing = [
                    Double.random(in: 1.5...6.0, using: &random),
                    Double.random(in: 1.5...6.0, using: &random),
                    Double.random(in: 1.5...6.0, using: &random),
                ]
            }
            if trial % 5 == 0 { fractal.mengerFold = true }
            if trial % 6 == 1 { fractal.foldSmoothness = Double.random(in: 0...0.4, using: &random) }
            if trial % 5 == 2 {
                fractal.slice4D = BoundingBallTests.randomSlice(sliceW: -1.5...1.5, using: &random)
            }
            if trial % 6 == 3 {
                fractal.cutout.kind = trial % 12 == 3 ? .slice : .sphere
                fractal.cutout.offset = Double.random(in: -1.5...1.5, using: &random)
                fractal.cutout.radius = Double.random(in: 0.3...1.8, using: &random)
            }
            let nearest = try Self.nearestInside(for: fractal, gpu)
            let overshoots = nearest.count { $0 < 1 }
            #expect(overshoots == 0, "trial \(trial): \(overshoots) starts overshot (min \(nearest.min() ?? 1) ×), settings \(fractal)")
        }
    }

    @Test func theEverydayShapesNeverOvershoot() throws {
        let gpu = try TestGPU()
        for (name, fractal) in Self.everyday {
            let nearest = try Self.nearestInside(for: fractal, gpu)
            let overshoots = nearest.count { $0 < 1 }
            #expect(overshoots == 0, "\(name): \(overshoots) of \(nearest.count) starts have a point inside the shape at \(nearest.min() ?? 1) × their estimate")
        }
    }

    /// Rays that travel inside the solid (Glass, Subsurface) step by the size of a negative
    /// estimate, so from a start inside the shape no point nearer than that may be outside.
    /// Bug fix (2026-12-31, outside review #1): Sphere Inversion used the plain scaling for a
    /// negative distance, which is too long away from the inversion's sphere: with the center
    /// close to the shape ("interior inversion") 936 of 1312 inside starts had open space within
    /// their estimate at 0 iterations, the nearest at 0.8 × it. The shapes are tried at 0 and 2 iterations, where there is solid to be inside
    /// of, from starts crowded round the middle. Without the sphere fold, whose derivative is an
    /// approximation on either side of the surface (`randomShapesOvershootByLessThanHalf`).
    @Test func theEverydayShapesNeverOvershootFromInside() throws {
        let gpu = try TestGPU()
        var invertedFromInside = Fractal()
        invertedFromInside.warp.inversionEnabled = true
        invertedFromInside.warp.inversionCenter = [0, 0, 0]
        invertedFromInside.warp.inversionRadius = 1
        var twistedHard = Fractal()
        twistedHard.warp.twist = SpaceWarp.twistRange.upperBound
        twistedHard.warp.bend = SpaceWarp.bendRange.upperBound
        let shapes = Self.everyday.filter { !$0.1.sphereFold }
            + [("inversion centered in the solid", invertedFromInside), ("hardest twist + bend", twistedHard)]
        var insideStarts: [String: Int] = [:]
        for (name, shape) in shapes {
            for iterations in [0, 2] {
                var fractal = shape
                fractal.iterations = iterations
                let nearest = try Self.nearestOutside(for: fractal, gpu)
                insideStarts[name, default: 0] += nearest.count
                let overshoots = nearest.count { $0 < 1 }
                #expect(overshoots == 0, "\(name), \(iterations) iterations: \(overshoots) of \(nearest.count) inside starts have a point outside the shape at \(nearest.min() ?? 1) × their estimate")
            }
        }
        // The warps this test was written for must have been tried from enough starts to mean it.
        for name in ["inversion centered in the solid", "interior inversion", "twist + bend", "hardest twist + bend"] {
            #expect(insideStarts[name, default: 0] > 200, "\(name): only \(insideStarts[name, default: 0]) starts were inside the shape")
        }
    }

    /// Random settings from the whole range, 8 iterations or more. Some overshoot: of 300 tried
    /// (before the 0.9 step share), 14 had a point inside the shape, the nearest at 0.6 × the estimate,
    /// mostly at scales below 1.6. Fewer iterations overshoot more (down to 0.5 × at 2 to 6). The
    /// bound catches a broken derivative, which overshoots far more (docs/features/shape.md, Known limits).
    @Test func randomShapesOvershootByLessThanHalf() throws {
        let gpu = try TestGPU()
        var random = SplitMix64(seed: 48)
        for trial in 0..<60 {
            var fractal = BoundingBallTests.randomFractal(using: &random)
            fractal.iterations = Int.random(in: 8...20, using: &random)
            fractal.boxFold = trial % 4 != 3
            fractal.boxFoldLimit = Double.random(in: Fractal.boxFoldLimitRange, using: &random)
            fractal.sphereFold = trial % 4 != 2
            fractal.sphereOuterRadius = Double.random(in: Fractal.sphereRadiusRange, using: &random)
            fractal.sphereInnerRadius = Double.random(in: 0...fractal.sphereOuterRadius, using: &random)
            let nearest = try Self.nearestInside(for: fractal, gpu).min() ?? 1
            #expect(nearest >= 0.5, "trial \(trial): a point inside the shape at \(nearest) × the estimate, settings \(fractal)")
        }
    }

    /// Extreme sphere-fold settings (inner radius 0, outer 4, scale 3, 20 iterations) grow `stretch`
    /// past float32 max without a bailout; every pixel of the rendered picture must stay finite.
    @MainActor
    @Test func extremeSphereFoldRendersWithoutNaN() {
        var scene = SceneModel()
        scene.fractal.iterations = 20
        scene.fractal.scale = 3
        scene.fractal.boxFold = true
        scene.fractal.boxFoldLimit = 0.5
        scene.fractal.sphereFold = true
        scene.fractal.sphereInnerRadius = 0
        scene.fractal.sphereOuterRadius = 4
        let values = ReferenceImageTests.renderer.renderAccumulation(
            width: 64, height: 64, samples: 1, scene: scene, debugView: .shaded
        ).rgbaFloats()
        let nonFinite = values.count { !$0.isFinite }
        #expect(nonFinite == 0, "\(nonFinite) non-finite floats in extreme sphere-fold render")
    }

    /// Per start point outside the shape: the nearest distance, as a share of its estimate, at
    /// which a point inside the shape was found (1: none, or the start is inside).
    static func nearestInside(for fractal: Fractal, _ gpu: TestGPU) throws -> [Float] {
        try nearestAcross(for: fractal, gpu).map { $0 < 0 ? 1 : $0 }
    }

    /// The same for the starts inside the shape only, from `crowdedPoints`: the nearest distance,
    /// as a share of the estimate's size, at which a point outside the shape was found (1: none).
    static func nearestOutside(for fractal: Fractal, _ gpu: TestGPU) throws -> [Float] {
        try nearestAcross(for: fractal, gpu, from: crowdedPoints).filter { $0 < 0 }.map { -$0 }
    }

    /// Starts for the inside case: a thin shape fills little of its bounding ball, and `points`
    /// put only a few dozen starts inside one.
    static let crowdedPoints: [SIMD4<Float>] = {
        var random = SplitMix64(seed: 61)
        return (0..<8192).map { _ in
            SIMD4(Float.random(in: -0.6...0.6, using: &random), Float.random(in: -0.6...0.6, using: &random),
                  Float.random(in: -0.6...0.6, using: &random), 0)
        }
    }()

    /// What the kernel writes: positive for a start outside the shape, negative for one inside.
    private static func nearestAcross(for fractal: Fractal, _ gpu: TestGPU,
                                      from points: [SIMD4<Float>] = points) throws -> [Float] {
        // The kernel below can't say that an estimate was not a number: it compares it with 0,
        // and a NaN then reads as a start outside the shape with nothing found near it, a pass.
        // So the estimates at the starts are read too, and checked there.
        _ = try ExtendedStackTests.estimates(for: fractal, key: PipelineKey(for: fractal), gpu, at: points)
        let kernel = try gpu.kernel("safeDistanceCheck", key: PipelineKey(for: fractal))
        return try gpu.run(kernel, [.value(FractalUniforms(fractal)), .list(points)], width: points.count)
    }
}
