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
struct SafeDistanceTests {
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
        var tiled = Fractal()
        tiled.warp.repeatMode = .tile
        tiled.warp.repeatSpacing = [4.5, 4.5, 4.5]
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
                ("twist + bend", twistedBent), ("mirror repeat", mirrored), ("tile repeat", tiled)]
    }

    /// Shifted fold planes are still exact mirrors, so without a sphere fold random offsets never overshoot.
    @Test func randomPlaneOffsetsNeverOvershoot() throws {
        let gpu = try BoundingBallTests.GPU()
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
        let gpu = try BoundingBallTests.GPU()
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
        let gpu = try BoundingBallTests.GPU()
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
        let gpu = try BoundingBallTests.GPU()
        var random = SplitMix64(seed: 55)
        for trial in 0..<30 {
            var fractal = BoundingBallTests.randomFractal(using: &random)
            fractal.slice4D = Slice4D(
                isEnabled: true,
                foldAngle: Double.random(in: 0...360, using: &random),
                sliceW: Double.random(in: Slice4D.sliceWRange, using: &random),
                centreW: Double.random(in: Slice4D.centreWRange, using: &random),
                xw: Double.random(in: 0...360, using: &random),
                yw: Double.random(in: 0...360, using: &random),
                zw: Double.random(in: 0...360, using: &random)
            )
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
        let gpu = try BoundingBallTests.GPU()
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
                fractal.slice4D = Slice4D(
                    isEnabled: true,
                    foldAngle: Double.random(in: 0...360, using: &random),
                    sliceW: Double.random(in: -1.5...1.5, using: &random),
                    centreW: Double.random(in: Slice4D.centreWRange, using: &random),
                    xw: Double.random(in: 0...360, using: &random),
                    yw: Double.random(in: 0...360, using: &random),
                    zw: Double.random(in: 0...360, using: &random)
                )
            }
            let nearest = try Self.nearestInside(for: fractal, gpu)
            let overshoots = nearest.count { $0 < 1 }
            #expect(overshoots == 0, "trial \(trial): \(overshoots) starts overshot (min \(nearest.min() ?? 1) ×), settings \(fractal)")
        }
    }

    /// Off-center sphere inversion (exact conformal lower bound + empty hole ball), global Twist
    /// & Bend (exact local Lipschitz factor), and seamless Mirror domain repetition (1-Lipschitz
    /// triangle-wave fold at any spacing, even overlapping) must never overshoot on random shapes
    /// without a sphere fold (including combined with 4D Slice, Menger fold, Smoothness, and Cutout).
    @Test func randomSpaceWarpsNeverOvershoot() throws {
        let gpu = try BoundingBallTests.GPU()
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
                fractal.slice4D = Slice4D(
                    isEnabled: true,
                    foldAngle: Double.random(in: 0...360, using: &random),
                    sliceW: Double.random(in: -1.5...1.5, using: &random),
                    centreW: Double.random(in: Slice4D.centreWRange, using: &random),
                    xw: Double.random(in: 0...360, using: &random),
                    yw: Double.random(in: 0...360, using: &random),
                    zw: Double.random(in: 0...360, using: &random)
                )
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
        let gpu = try BoundingBallTests.GPU()
        for (name, fractal) in Self.everyday {
            let nearest = try Self.nearestInside(for: fractal, gpu)
            let overshoots = nearest.count { $0 < 1 }
            #expect(overshoots == 0, "\(name): \(overshoots) of \(nearest.count) starts have a point inside the shape at \(nearest.min() ?? 1) × their estimate")
        }
    }

    /// Random settings from the whole range, 8 iterations or more. Some overshoot: of 300 tried
    /// (before the 0.9 step share), 14 had a point inside the shape, the nearest at 0.6 × the estimate,
    /// mostly at scales below 1.6. Fewer iterations overshoot more (down to 0.5 × at 2 to 6). The
    /// bound catches a broken derivative, which overshoots far more (docs/features/shape.md, Known limits).
    @Test func randomShapesOvershootByLessThanHalf() throws {
        let gpu = try BoundingBallTests.GPU()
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

    /// Per start point: the nearest distance, as a share of its estimate, at which a point inside
    /// the shape was found (1: none).
    static func nearestInside(for fractal: Fractal, _ gpu: BoundingBallTests.GPU) throws -> [Float] {
        let function = try gpu.library.makeFunction(name: "safeDistanceCheck",
                                                    constantValues: PipelineKey(for: fractal).constantValues)
        let pipeline = try gpu.device.makeComputePipelineState(function: function)
        let count = points.count
        let output = try #require(gpu.device.makeBuffer(length: count * MemoryLayout<Float>.stride,
                                                         options: .storageModeShared))
        let input = try #require(gpu.device.makeBuffer(bytes: points, length: count * MemoryLayout<SIMD4<Float>>.stride,
                                                        options: .storageModeShared))
        let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        var uniforms = FractalUniforms(fractal)
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
        encoder.setBuffer(input, offset: 0, index: 1)
        encoder.setBuffer(output, offset: 0, index: 2)
        encoder.dispatchThreads(MTLSize(width: count, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        let values = output.contents().bindMemory(to: Float.self, capacity: count)
        return Array(UnsafeBufferPointer(start: values, count: count))
    }

    /// Space Warp `Tile` mode uses periodic modulo across cell walls, so marching rays across
    /// several cells of an asymmetric fractal (shifted, bent, plane-offset, sphere-inverted, or
    /// rotated via Placement) must never leap straight through an adjacent tile's solid surface.
    @Test func tiledAsymmetricFractalsNeverSkipAcrossCellSeams() throws {
        let gpu = try BoundingBallTests.GPU()

        // Exact asymmetric box sitting near the +x wall of each [-3, +3) tile cell:
        // a ray heading -x from near x = -2.5 sees d ≈ 3.7 in cell 0 and leaps clean over
        // cell -1's box at [-4.8, -3.2] unless steps are clamped at tile seams.
        var shiftedBox = Fractal()
        shiftedBox.iterations = 1
        shiftedBox.scale = 1.0
        shiftedBox.foldPasses = 1
        shiftedBox.planes = [
            FoldPlane(normal: [1, 0, 0], offset: -10),
            FoldPlane(normal: [0, 1, 0], offset: -10),
        ]
        shiftedBox.preTransform.translation = [-2.0, 0, 0]
        shiftedBox.postTransform.rotation = .zero
        shiftedBox.shape = BaseShape(kind: .box, size: 0.7)
        shiftedBox.warp.repeatMode = .tile
        shiftedBox.warp.repeatX = true
        shiftedBox.warp.repeatY = false
        shiftedBox.warp.repeatZ = true
        shiftedBox.warp.repeatSpacing = [6.0, 6.0, 6.0]
        shiftedBox.warp.maxMarchDistance = 40

        var shiftedKIFS = Fractal()
        shiftedKIFS.iterations = 5
        shiftedKIFS.scale = 2.0
        shiftedKIFS.preTransform.translation = [-1.6, 0, 0]
        shiftedKIFS.warp.repeatMode = .tile
        shiftedKIFS.warp.repeatX = true
        shiftedKIFS.warp.repeatY = false
        shiftedKIFS.warp.repeatZ = true
        shiftedKIFS.warp.repeatSpacing = [6.5, 6.5, 6.5]
        shiftedKIFS.warp.maxMarchDistance = 40

        var bentAndOffset = Fractal()
        bentAndOffset.iterations = 6
        bentAndOffset.planes[0].offset = -0.3
        bentAndOffset.planes[1].offset = 0.25
        bentAndOffset.preTransform.translation = [0.6, 0, -0.8]
        bentAndOffset.warp.bend = 25
        bentAndOffset.warp.repeatMode = .tile
        bentAndOffset.warp.repeatX = true
        bentAndOffset.warp.repeatY = true
        bentAndOffset.warp.repeatZ = true
        bentAndOffset.warp.repeatSpacing = [5.5, 5.5, 5.5]
        bentAndOffset.warp.maxMarchDistance = 40

        var invertedTiled = Fractal()
        invertedTiled.iterations = 6
        invertedTiled.warp.inversionEnabled = true
        invertedTiled.warp.inversionCenter = [1.2, -1.5, 0.4]
        invertedTiled.warp.inversionRadius = 1.4
        invertedTiled.warp.repeatMode = .tile
        invertedTiled.warp.repeatX = true
        invertedTiled.warp.repeatY = false
        invertedTiled.warp.repeatZ = true
        invertedTiled.warp.repeatSpacing = [6.5, 6.5, 6.5]
        invertedTiled.warp.maxMarchDistance = 40

        let rotatedPlacement = Placement(position: [1.5, -0.5, 0.8], rotation: [18, 37, -12], size: 1.4)

        let cases: [(String, Fractal, Placement, Bool)] = [
            ("shifted box tile", shiftedBox, Placement(), true),
            ("shifted KIFS tile", shiftedKIFS, Placement(), false),
            ("bent + offset tile", bentAndOffset, Placement(), false),
            ("inverted tile", invertedTiled, Placement(), false),
            ("rotated placement tile", shiftedBox, rotatedPlacement, true),
        ]

        // 512 deterministic rays spanning several tile cells, including grazing-angle rays right on
        // cell seams at large coordinates (guarding against float32 ULP rounding stalls).
        var random = SplitMix64(seed: 6101)
        let rayCount = 512
        var origins: [SIMD4<Float>] = [
            SIMD4(99.0, 2.0, 0.0, 0),
            SIMD4(-99.0, 2.0, 0.0, 0),
            SIMD4(3.0, 2.0, 99.0, 0),
            SIMD4(99.0, 2.0, 99.0, 0),
        ]
        var directions: [SIMD4<Float>] = [
            SIMD4(-1.1e-7, 0.0, 1.0, 0),
            SIMD4(1.1e-7, 0.0, -1.0, 0),
            SIMD4(1.0, 0.0, -2.0e-7, 0),
            SIMD4(-2.0e-7, 0.0, -1.1e-7, 0),
        ]
        for _ in origins.count..<rayCount {
            let ox = Float.random(in: -9...9, using: &random)
            let oy = Float.random(in: -2.5...2.5, using: &random)
            let oz = Float.random(in: -9...9, using: &random)
            origins.append(SIMD4(ox, oy, oz, 0))
            let dx = Float.random(in: -1...1, using: &random)
            let dy = Float.random(in: -0.35...0.35, using: &random)
            let dz = Float.random(in: -1...1, using: &random)
            let dir = simd_normalize(SIMD3(abs(dx) < 0.05 ? 0.5 : dx, dy, dz))
            directions.append(SIMD4(dir.x, dir.y, dir.z, 0))
        }
        let originsBuffer = try #require(gpu.device.makeBuffer(
            bytes: origins, length: rayCount * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared))
        let directionsBuffer = try #require(gpu.device.makeBuffer(
            bytes: directions, length: rayCount * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared))
        let skippedBuffer = try #require(gpu.device.makeBuffer(
            length: rayCount * MemoryLayout<UInt32>.stride, options: .storageModeShared))

        for (label, fractal, placement, checkStalls) in cases {
            let function = try gpu.library.makeFunction(name: "multiCellMarchCheck",
                                                        constantValues: PipelineKey(for: fractal).constantValues)
            let pipeline = try gpu.device.makeComputePipelineState(function: function)
            let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
            let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
            var uniforms = FractalUniforms(fractal, placement: placement)
            var maxDistance: Float = 24.0
            encoder.setComputePipelineState(pipeline)
            encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
            encoder.setBuffer(originsBuffer, offset: 0, index: 1)
            encoder.setBuffer(directionsBuffer, offset: 0, index: 2)
            encoder.setBytes(&maxDistance, length: MemoryLayout<Float>.stride, index: 3)
            encoder.setBuffer(skippedBuffer, offset: 0, index: 4)
            encoder.dispatchThreads(MTLSize(width: rayCount, height: 1, depth: 1),
                                    threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
            encoder.endEncoding()
            commandBuffer.commit()
            commandBuffer.waitUntilCompleted()

            let pointer = skippedBuffer.contents().bindMemory(to: UInt32.self, capacity: rayCount)
            let results = UnsafeBufferPointer(start: pointer, count: rayCount)
            let skippedCount = results.count { $0 == 1 }
            let stalledCount = results.count { $0 == 2 }
            #expect(skippedCount == 0, "\(label): \(skippedCount) of \(rayCount) rays skipped through an adjacent tile's surface")
            if checkStalls {
                #expect(stalledCount == 0, "\(label): \(stalledCount) of \(rayCount) rays stalled on a cell seam")
            }
        }
    }

    /// Tile mode with small copies close together: boxes of half-side 0.2, one per unit, on x and z.
    /// A ray 200 long can cross more cell walls than it has steps.
    static var denseTiles: Fractal {
        var fractal = Fractal(iterations: 1, planes: [FoldPlane(normal: [1, 0, 0]), FoldPlane(normal: [0, 1, 0])],
                              preTransform: FractalTransform(), postTransform: FractalTransform(),
                              scale: 1, centre: [0, 0, 0], shape: BaseShape(size: 0.2))
        fractal.warp.repeatMode = .tile
        fractal.warp.repeatSpacing = [1, 1, 1]
        fractal.warp.maxMarchDistance = 200
        return fractal
    }

    /// Open sky must not count as a hit because the ray ran out of steps: sunlit ground went black
    /// and false surfaces stood at the horizon.
    @Test func longRaysOverDenseTilesReachTheSky() throws {
        let rays: [(String, SIMD3<Float>, SIMD3<Float>)] = [
            ("level, over the boxes", [0.3, 0.8, 0.1], [1, 0, 0.4]),
            ("rising slowly from just over them", [0.3, 0.5, 0.1], [1, 0.01, 1]),
            ("from under them, going away", [0.3, -0.6, 0.1], [1, -0.02, -1]),
            ("along the open lane between two rows", [0.3, 0, 0.45], [1, 0, 0]),
            ("rising out of the lane", [0.3, 0, 0.45], [1, 0.001, 0]),
        ]
        for placement in [Placement(), Placement(position: [0, 0, 0], rotation: .zero, size: 2)] {
            let size = Float(placement.size)
            for stepLimit: UInt32 in [160, 256] {
                let results = try Self.longMarch(Self.denseTiles, placement, stepLimit: stepLimit,
                                                 origins: rays.map { $0.1 * size }, directions: rays.map(\.2))
                let hits = zip(rays, results).filter { $0.1.x != 0 }.map { "\($0.0.0) after \($0.1.z) steps" }
                #expect(hits.isEmpty, "size \(size), \(stepLimit) steps, open sky counted as a hit: \(hits)")
            }
        }
    }

    /// The other way round: skipping the empty space must not lose a far copy. Rays from high up come
    /// down among the boxes 60 to 180 away; each must hit where walking the same ray in tiny steps
    /// through boxes laid out by hand does.
    @Test func longRaysOverDenseTilesStillHitFarCopies() throws {
        var random = SplitMix64(seed: 2112)
        var origins: [SIMD3<Float>] = [], directions: [SIMD3<Float>] = [], expected: [Double] = []
        while origins.count < 48 {
            let origin = SIMD3<Double>(.random(in: -1...1, using: &random), .random(in: 10...30, using: &random),
                                       .random(in: -1...1, using: &random))
            let far = Double.random(in: 60...180, using: &random), angle = Double.random(in: 0...(2 * .pi), using: &random)
            let direction = simd_normalize(SIMD3(far * cos(angle), 0, far * sin(angle)) - origin)
            // Only between the heights of the boxes' tops and bottoms can there be a hit.
            let top = (0.2 - origin.y) / direction.y, bottom = (-0.2 - origin.y) / direction.y
            guard let hit = stride(from: top, to: bottom, by: 0.0005).first(where: { t in
                let p = origin + t * direction
                return abs(p.x - p.x.rounded()) < 0.2 && abs(p.z - p.z.rounded()) < 0.2
            }) else { continue }
            origins.append(SIMD3<Float>(origin))
            directions.append(SIMD3<Float>(direction))
            expected.append(hit)
        }
        let results = try Self.longMarch(Self.denseTiles, Placement(), stepLimit: 160,
                                         origins: origins, directions: directions)
        // A ray that only clips a corner may pass by a hair in float: at most one of them.
        let wrong = zip(results, expected).filter { $0.x == 0 || abs(Double($0.y) - $1) > 0.01 }
        #expect(wrong.count <= 1, "\(wrong.count) of \(expected.count) rays missed their box: \(wrong.prefix(4))")
    }

    /// `tiledAsymmetricFractalsNeverSkipAcrossCellSeams` sees a ray stuck on a cell wall as one that
    /// ran out of steps, and in open air that now ends as a miss: so the steps are counted here. The
    /// rays graze the walls far out, where float is coarse.
    @Test func grazingRaysDoNotStallOnCellWalls() throws {
        var fractal = Self.denseTiles
        fractal.warp.repeatSpacing = [6, 6, 6]
        fractal.warp.maxMarchDistance = 40
        let results = try Self.longMarch(
            fractal, Placement(), stepLimit: 256,
            origins: [[99, 0, 1], [-99, 0, 1], [3, 0, 99], [99, 0, 99]],
            directions: [[-1.1e-7, 0, 1], [1.1e-7, 0, -1], [1, 0, -2e-7], [-2e-7, 0, -1.1e-7]])
        #expect(results.allSatisfy { $0.z < 60 }, "steps to cross 40 units, some 7 walls: \(results.map(\.z))")
    }

    /// The empty space skipped beside the copies must hold no part of them: one repeated axis (a
    /// cylinder), a twisted copy, and one turned inside out, whose reach is not its bounding radius.
    @Test func nothingLiesInTheSpaceSkippedBesideTheCopies() throws {
        // Solid boxes that nearly fill their bounding radius, so a reach taken too small cuts them.
        var row = Self.denseTiles
        row.shape = BaseShape(size: 1)
        row.warp.repeatZ = false
        row.warp.repeatSpacing = [5, 5, 5]
        var twisted = row
        twisted.warp.repeatZ = true
        twisted.warp.twist = 50
        twisted.warp.bend = 20
        // The box's near face lands at y = -2.2 + 9 / 1.3 = 4.7, far outside its bounding radius of 1.6.
        var inverted = Self.denseTiles
        inverted.shape = BaseShape(size: 0.9)
        inverted.warp.repeatSpacing = [12, 12, 12]
        inverted.warp.inversionEnabled = true
        inverted.warp.inversionCenter = [0, -2.2, 0]
        inverted.warp.inversionRadius = 3
        #expect(simd_length(inverted.warp.inversionCenter) > inverted.unwarpedEstimatedBoundingRadius + 0.05,
                "the test wants an inversion with a finite reach")
        let gpu = try BoundingBallTests.GPU()
        var random = SplitMix64(seed: 2113)
        let count = 1024
        var origins: [SIMD4<Float>] = [], directions: [SIMD4<Float>] = []
        for _ in 0..<count {
            // From well outside, aimed at somewhere among the copies.
            let side: Float = Bool.random(using: &random) ? 1 : -1
            let origin = SIMD3(Float.random(in: -8...8, using: &random), side * Float.random(in: 8...12, using: &random),
                               Float.random(in: -12...12, using: &random))
            let target = SIMD3(Float.random(in: -8...8, using: &random), Float.random(in: -6...6, using: &random),
                               Float.random(in: -4...4, using: &random))
            origins.append(SIMD4(origin, 0))
            directions.append(SIMD4(simd_normalize(target - origin), 0))
        }
        for (label, fractal) in [("row", row), ("twisted", twisted), ("inverted", inverted)] {
            var uniforms = FractalUniforms(fractal, placement: Placement(position: [0.3, 0.2, -0.4], rotation: [10, 20, 5], size: 1.3))
            var maxDistance: Float = 30
            let skipped: [UInt32] = try Self.run("multiCellMarchCheck", for: fractal, count: count, gpu) { encoder, output in
                encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
                encoder.setBytes(&maxDistance, length: MemoryLayout<Float>.stride, index: 3)
                encoder.setBuffer(output, offset: 0, index: 4)
                try Self.setRays(origins, directions, on: encoder, gpu)
            }
            let through = skipped.count { $0 == 1 }
            #expect(through == 0, "\(label): \(through) of \(count) rays went through a copy")
        }
    }

    /// `longTileMarchCheck` for each ray: x = 1 hit or 0 miss, y = distance along the ray, z = steps.
    static func longMarch(_ fractal: Fractal, _ placement: Placement, stepLimit: UInt32,
                          origins: [SIMD3<Float>], directions: [SIMD3<Float>]) throws -> [SIMD4<Float>] {
        let gpu = try BoundingBallTests.GPU()
        var uniforms = FractalUniforms(fractal, placement: placement)
        var stepLimit = stepLimit
        return try run("longTileMarchCheck", for: fractal, count: origins.count, gpu) { encoder, output in
            encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
            encoder.setBytes(&stepLimit, length: MemoryLayout<UInt32>.stride, index: 3)
            encoder.setBuffer(output, offset: 0, index: 4)
            try setRays(origins.map { SIMD4($0, 0) }, directions.map { SIMD4($0, 0) }, on: encoder, gpu)
        }
    }

    private static func setRays(_ origins: [SIMD4<Float>], _ directions: [SIMD4<Float>],
                                on encoder: MTLComputeCommandEncoder, _ gpu: BoundingBallTests.GPU) throws {
        let length = origins.count * MemoryLayout<SIMD4<Float>>.stride
        encoder.setBuffer(try #require(gpu.device.makeBuffer(bytes: origins, length: length, options: .storageModeShared)),
                          offset: 0, index: 1)
        encoder.setBuffer(try #require(gpu.device.makeBuffer(bytes: directions, length: length, options: .storageModeShared)),
                          offset: 0, index: 2)
    }

    /// Runs a test kernel once per ray and returns what it wrote, one `Value` each.
    private static func run<Value>(_ kernel: String, for fractal: Fractal, count: Int, _ gpu: BoundingBallTests.GPU,
                                   bind: (MTLComputeCommandEncoder, MTLBuffer) throws -> Void) throws -> [Value] {
        let function = try gpu.library.makeFunction(name: kernel, constantValues: PipelineKey(for: fractal).constantValues)
        let pipeline = try gpu.device.makeComputePipelineState(function: function)
        let output = try #require(gpu.device.makeBuffer(length: count * MemoryLayout<Value>.stride, options: .storageModeShared))
        let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        try bind(encoder, output)
        encoder.dispatchThreads(MTLSize(width: count, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        #expect(commandBuffer.status == .completed)
        return Array(UnsafeBufferPointer(start: output.contents().bindMemory(to: Value.self, capacity: count), count: count))
    }
}
