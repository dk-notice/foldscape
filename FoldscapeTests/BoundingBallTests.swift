import Metal
import simd
import Testing
@testable import Foldscape

/// The marcher only looks inside `boundingRadius()` (DistanceEstimate.h), so any part of the
/// shape outside it would be silently cut off. This samples the distance estimate on shells
/// at and beyond that radius, for random settings from the whole allowed range, and checks
/// that every sample is outside the shape (a positive estimate).
@Suite(.tags(.gpu))
struct BoundingBallTests {
    static let pointsPerShell = 4096
    static let shellCount = 4

    @Test func shapeStaysInsideTheBoundingBall() throws {
        let gpu = try GPU()
        var random = SplitMix64(seed: 4)
        for trial in 0..<60 {
            let fractal = Self.randomFractal(using: &random)
            let smallest = try Self.smallestEstimate(for: fractal, gpu)
            #expect(smallest > 0, "trial \(trial): an estimate of \(smallest) on or outside the ball, settings \(fractal)")
        }
    }


    /// Scale exactly 1 (copies, no shrinking) has its own bound, ρ + n·T. Each base shape, with
    /// big shifts, the second fold and a rotation step, the way the megastructure uses them.
    @Test(arguments: BaseShape.Kind.allCases)
    func scaleOneStaysInsideTheBoundingBall(kind: BaseShape.Kind) throws {
        let gpu = try GPU()
        let kindIndex = try #require(BaseShape.Kind.allCases.firstIndex(of: kind))
        var random = SplitMix64(seed: 11 + UInt64(kindIndex))
        for trial in 0..<12 {
            var fractal = Self.randomFractal(using: &random)
            fractal.scale = 1
            fractal.shape.kind = kind
            fractal.foldsTwice = trial % 2 == 0
            let smallest = try Self.smallestEstimate(for: fractal, gpu)
            #expect(smallest > 0, "\(kind) trial \(trial): an estimate of \(smallest) on or outside the ball, settings \(fractal)")
        }
    }

    /// The box fold pulls points in by up to 2√3 × its limit; the sphere fold only pushes them out
    /// (step 47a). Random settings with one or both on, across their full ranges.
    @Test func boxAndSphereFoldsStayInsideTheBoundingBall() throws {
        let gpu = try GPU()
        var random = SplitMix64(seed: 47)
        for trial in 0..<45 {
            var fractal = Self.randomFractal(using: &random)
            fractal.boxFold = trial % 3 != 2
            fractal.boxFoldLimit = Double.random(in: Fractal.boxFoldLimitRange, using: &random)
            fractal.sphereFold = trial % 3 != 1
            fractal.sphereOuterRadius = Double.random(in: Fractal.sphereRadiusRange, using: &random)
            fractal.sphereInnerRadius = Double.random(in: 0...fractal.sphereOuterRadius, using: &random)
            if trial % 5 == 0 { fractal.scale = 1 }
            let smallest = try Self.smallestEstimate(for: fractal, gpu)
            #expect(smallest > 0, "trial \(trial): an estimate of \(smallest) on or outside the ball, settings \(fractal)")
        }
    }


    /// Per-plane fold offsets: negative offsets pull points inward by up to 2|offset| per fold
    /// pass (and twice that with Fold twice), positive offsets only push outward.
    @Test func planeOffsetsStayInsideTheBoundingBall() throws {
        let gpu = try GPU()
        var random = SplitMix64(seed: 49)
        for trial in 0..<45 {
            var fractal = Self.randomFractal(using: &random)
            for i in fractal.planes.indices {
                fractal.planes[i].offset = Double.random(in: FoldPlane.offsetRange, using: &random)
            }
            if trial % 4 == 0 { fractal.scale = 1 }
            if trial % 3 == 0 { fractal.foldsTwice = true }
            let smallest = try Self.smallestEstimate(for: fractal, gpu)
            #expect(smallest > 0, "trial \(trial): an estimate of \(smallest) on or outside the ball, settings \(fractal)")
        }
    }


    /// Smooth folding (step 53): each plane's C² fillet shifts points by at most k/3 per fold pass
    /// (and twice that with Fold twice), so the bounding ball must stay positive across the full range.
    @Test func smoothFoldingStaysInsideTheBoundingBall() throws {
        let gpu = try GPU()
        var random = SplitMix64(seed: 53)
        for trial in 0..<45 {
            var fractal = Self.randomFractal(using: &random)
            fractal.foldSmoothness = Double.random(in: Fractal.foldSmoothnessRange, using: &random)
            for i in fractal.planes.indices where trial % 2 == 0 {
                fractal.planes[i].offset = Double.random(in: FoldPlane.offsetRange, using: &random)
            }
            if trial % 4 == 0 { fractal.scale = 1 }
            if trial % 3 == 0 { fractal.foldsTwice = true }
            let smallest = try Self.smallestEstimate(for: fractal, gpu)
            #expect(smallest > 0, "trial \(trial): an estimate of \(smallest) on or outside the ball, settings \(fractal)")
        }
    }


    /// Post-iteration cutouts only remove material (`max(d, cut) >= d`), so every shell distance
    /// stays both strictly positive and at least as large as the uncut fractal's distance, while
    /// actually carving space on the shells (confirming the cutout pipeline ran).
    @Test func cutoutsStayInsideTheBoundingBall() throws {
        let gpu = try GPU()
        var random = SplitMix64(seed: 54)
        var alteredShellPoints = 0
        for trial in 0..<30 {
            var uncut = Self.randomFractal(using: &random)
            if trial % 4 == 0 { uncut.scale = 1 }
            var cut = uncut
            cut.cutout.kind = trial % 2 == 0 ? .slice : .sphere
            cut.cutout.azimuth = Double.random(in: Cutout.azimuthRange, using: &random)
            cut.cutout.elevation = Double.random(in: Cutout.elevationRange, using: &random)
            cut.cutout.offset = Double.random(in: -2...2, using: &random)
            cut.cutout.center = [
                Double.random(in: -2...2, using: &random),
                Double.random(in: -2...2, using: &random),
                Double.random(in: -2...2, using: &random),
            ]
            cut.cutout.radius = Double.random(in: 0...2.5, using: &random)

            let uncutEstimates = try Self.estimates(for: uncut, library: gpu.library, device: gpu.device, queue: gpu.queue)
            let cutEstimates = try Self.estimates(for: cut, library: gpu.library, device: gpu.device, queue: gpu.queue)
            let smallest = cutEstimates.min() ?? 0
            #expect(smallest > 0, "trial \(trial): an estimate of \(smallest) on or outside the ball, settings \(cut)")

            var shrankCount = 0
            for i in cutEstimates.indices {
                if cutEstimates[i] < uncutEstimates[i] - 1e-5 { shrankCount += 1 }
                if cutEstimates[i] > uncutEstimates[i] + 1e-4 { alteredShellPoints += 1 }
            }
            #expect(shrankCount == 0, "trial \(trial): cutout shrank bounding-shell distance at \(shrankCount) points")
        }
        #expect(alteredShellPoints > 0, "expected cutouts to alter at least some shell distances across 30 trials")
    }

    /// 4D KIFS slices (step 55): 4D base-shape reach, 4D centre length, 4D box fold (`4 × limit`),
    /// and worst-case 4D fold/smoothness shifts keep every 3D slice inside the bounding ball across
    /// all options (including scale 1, Fold twice, negative plane offsets, smooth folding, box/sphere folds).
    @Test func slice4DStaysInsideTheBoundingBall() throws {
        let gpu = try GPU()
        var random = SplitMix64(seed: 55)
        for trial in 0..<45 {
            var fractal = Self.randomFractal(using: &random)
            fractal.slice4D = Slice4D(
                isEnabled: true,
                foldAngle: Double.random(in: 0...360, using: &random),
                sliceW: Double.random(in: -2...2, using: &random),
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
            if trial % 4 == 0 { fractal.scale = 1 }
            if trial % 5 == 0 {
                fractal.boxFold = true
                fractal.boxFoldLimit = Double.random(in: Fractal.boxFoldLimitRange, using: &random)
            }
            if trial % 6 == 0 {
                fractal.sphereFold = true
                fractal.sphereOuterRadius = Double.random(in: Fractal.sphereRadiusRange, using: &random)
                fractal.sphereInnerRadius = Double.random(in: 0...fractal.sphereOuterRadius, using: &random)
            }
            let smallest = try Self.smallestEstimate(for: fractal, gpu)
            #expect(smallest > 0, "trial \(trial): an estimate of \(smallest) on or outside the ball, settings \(fractal)")
        }
    }


    /// Menger Z-fold (offset 0…1), interleaved mid-fold splits/rotations, and two-stage hybrid
    /// schedules (including mixed Scale 1 and Scale > 1 stages, smooth folding, box/sphere folds,
    /// and 4D slicing) must stay strictly inside `boundingRadius()`.
    @Test func mengerMidFoldAndHybridSchedulesStayInsideTheBoundingBall() throws {
        let gpu = try GPU()
        var random = SplitMix64(seed: 59)
        let detailFolds = IterationSchedule.Fold.allCases
        for trial in 0..<45 {
            var fractal = Self.randomFractal(using: &random)
            fractal.mengerFold = trial % 3 != 2
            fractal.mengerOffset = Double.random(in: Fractal.mengerOffsetRange, using: &random)
            if trial % 2 == 0 {
                fractal.foldsTwice = true
                fractal.midFoldSplit = trial % 4 == 0 ? 0 : Int.random(in: 1..<fractal.planes.count, using: &random)
                fractal.rotateBetweenFolds = [
                    Double.random(in: -180...180, using: &random),
                    Double.random(in: -180...180, using: &random),
                    Double.random(in: -180...180, using: &random),
                ]
            }
            if trial % 3 != 0 {
                let detailScale = trial % 6 == 1 ? 1.0 : Double.random(in: Fractal.scaleRange, using: &random)
                fractal.schedule = IterationSchedule(
                    isEnabled: true,
                    startIteration: Int.random(in: 1...max(1, fractal.iterations - 1), using: &random),
                    fold: detailFolds[trial % detailFolds.count],
                    scale: detailScale,
                    centre: [
                        Double.random(in: Fractal.centreRange, using: &random),
                        Double.random(in: Fractal.centreRange, using: &random),
                        Double.random(in: Fractal.centreRange, using: &random),
                    ],
                    mengerFold: trial % 2 == 1,
                    boxFold: trial % 5 == 0,
                    sphereFold: trial % 7 == 0
                )
            }
            if trial % 4 == 0 { fractal.scale = 1 }
            if trial % 4 == 1 { fractal.foldSmoothness = Double.random(in: Fractal.foldSmoothnessRange, using: &random) }
            if trial % 5 == 2 {
                fractal.slice4D = Slice4D(
                    isEnabled: true,
                    foldAngle: Double.random(in: 0...360, using: &random),
                    sliceW: Double.random(in: -2...2, using: &random),
                    centreW: Double.random(in: Slice4D.centreWRange, using: &random),
                    xw: Double.random(in: 0...360, using: &random),
                    yw: Double.random(in: 0...360, using: &random),
                    zw: Double.random(in: 0...360, using: &random)
                )
            }
            if fractal.boxFold || fractal.schedule.boxFold {
                fractal.boxFoldLimit = Double.random(in: Fractal.boxFoldLimitRange, using: &random)
            }
            if fractal.sphereFold || fractal.schedule.sphereFold {
                fractal.sphereOuterRadius = Double.random(in: Fractal.sphereRadiusRange, using: &random)
                fractal.sphereInnerRadius = Double.random(in: 0...fractal.sphereOuterRadius, using: &random)
            }
            let smallest = try Self.smallestEstimate(for: fractal, gpu)
            #expect(smallest > 0, "trial \(trial): an estimate of \(smallest) on or outside the ball, settings \(fractal)")
        }
    }

    /// Global Twist & Bend preserve |p| exactly (unchanged bounding ball), and off-center sphere
    /// inversion whose center lies outside `unwarpedBoundingRadius + 0.05` (with inverted bound
    /// within `maxMarchDistance`) stays strictly inside its computed `boundingRadius()`.
    @Test func boundedSpaceWarpsStayInsideTheBoundingBall() throws {
        let gpu = try GPU()
        var random = SplitMix64(seed: 60)
        let axes = SpaceWarp.Axis.allCases
        var checkedInversion = 0
        for trial in 0..<45 {
            var fractal = Self.randomFractal(using: &random)
            if trial % 5 == 0 { fractal.scale = 1 }
            fractal.warp.twist = Double.random(in: -180...180, using: &random)
            fractal.warp.bend = Double.random(in: -90...90, using: &random)
            fractal.warp.warpAxis = axes[trial % axes.count]
            if trial % 2 == 0 {
                let b = fractal.unwarpedEstimatedBoundingRadius
                var rawDir = SIMD3(
                    Double.random(in: -1...1, using: &random),
                    Double.random(in: -1...1, using: &random),
                    Double.random(in: -1...1, using: &random)
                )
                if simd_length(rawDir) < 1e-4 { rawDir = [0, -1, 0] }
                let dir = simd_normalize(rawDir)
                let dist = b + Double.random(in: 0.4...3.5, using: &random)
                fractal.warp.inversionEnabled = true
                fractal.warp.inversionCenter = dir * dist
                fractal.warp.inversionRadius = Double.random(in: 0.5...3.0, using: &random)
                fractal.warp.maxMarchDistance = 200
            }
            if !fractal.isUnbounded {
                if fractal.warp.inversionEnabled { checkedInversion += 1 }
                let smallest = try Self.smallestEstimate(for: fractal, gpu)
                #expect(smallest > 0, "trial \(trial): an estimate of \(smallest) on or outside the ball, settings \(fractal)")
            }
        }
        #expect(checkedInversion > 10, "expected bounded sphere inversion trials to run (only \(checkedInversion))")
    }


    /// A morph (step 12b) from each shape kind to every kind, at several amounts. Tight on
    /// purpose: no shifts and a small centre, so the ball is the shapes' reach, and one shape small,
    /// the other big (either end), so dropping the second shape's reach fails the test. Half at
    /// scale 1, with both shapes cut along different axes. (The random tests above cover shifts.)
    @Test(arguments: BaseShape.Kind.allCases)
    func morphStaysInsideTheBoundingBall(from kind: BaseShape.Kind) throws {
        let gpu = try GPU()
        let kindIndex = try #require(BaseShape.Kind.allCases.firstIndex(of: kind))
        var random = SplitMix64(seed: 31 + UInt64(kindIndex))
        func value(_ range: ClosedRange<Double>) -> Double { Double.random(in: range, using: &random) }
        var trial = 0
        for target in BaseShape.Kind.allCases {
            for amount in [0.25, 0.5, 0.75] {
                var fractal = Self.randomFractal(using: &random)
                fractal.preTransform.translation = .zero
                fractal.postTransform.translation = .zero
                fractal.shiftBetweenFolds = .zero
                fractal.centre = [value(-0.3...0.3), value(-0.3...0.3), value(-0.3...0.3)]
                var second = fractal.shape
                fractal.shape.kind = kind
                second.kind = target
                let small = value(0.1...0.3), big = value(1.5...2)
                fractal.shape.size = trial % 2 == 0 ? small : big
                second.size = trial % 2 == 0 ? big : small
                fractal.shape.cutRadius = 0
                second.cutRadius = 0
                if trial % 3 == 0 {
                    fractal.scale = 1
                    fractal.shape.cutRadius = value(0...0.5)
                    second.cutRadius = value(0...0.5)
                    fractal.shape.cutAxis = .x
                    second.cutAxis = trial % 2 == 0 ? .y : .z
                }
                fractal.shapeMorph = ShapeMorph(shape: second, amount: amount)
                let smallest = try Self.smallestEstimate(for: fractal, gpu)
                #expect(smallest > 0, "\(kind) → \(target) at \(amount): an estimate of \(smallest) on or outside the ball, settings \(fractal)")
                trial += 1
            }
        }
    }

    /// A fractal drawn from the full ranges the model allows. Scale is drawn from 1…3, so the
    /// stretch just above 1 (where the backward bound takes over from |c| + T·s/(s − 1)) is covered.
    static func randomFractal(using random: inout SplitMix64) -> Fractal {
        func value(_ range: ClosedRange<Double>) -> Double { Double.random(in: range, using: &random) }
        func vector(_ range: ClosedRange<Double>) -> SIMD3<Double> { [value(range), value(range), value(range)] }
        func transform() -> FractalTransform {
            FractalTransform(rotation: vector(FractalTransform.rotationRange),
                             translation: vector(FractalTransform.translationRange))
        }
        let planeCount = Int.random(in: Fractal.planeCountRange, using: &random)
        let kinds = BaseShape.Kind.allCases
        let axes = BaseShape.Axis.allCases
        let shape = BaseShape(kind: kinds[Int.random(in: kinds.indices, using: &random)],
                              size: value(BaseShape.sizeRange),
                              thickness: value(BaseShape.thicknessRange),
                              rounding: value(BaseShape.roundingRange),
                              cutRadius: Bool.random(using: &random) ? 0 : value(BaseShape.cutRadiusRange),
                              cutAxis: axes[Int.random(in: axes.indices, using: &random)])
        return Fractal(
            iterations: Int.random(in: Fractal.iterationRange, using: &random),
            planes: (0..<planeCount).map { _ in FoldPlane(normal: vector(-1...1)).normalized() },
            foldPasses: Int.random(in: Fractal.foldPassRange, using: &random),
            preTransform: transform(),
            rotationStep: Bool.random(using: &random) ? .zero : vector(-30...30),
            foldsTwice: Bool.random(using: &random),
            shiftBetweenFolds: vector(FractalTransform.translationRange),
            postTransform: transform(),
            scale: value(Fractal.scaleRange),
            centre: vector(Fractal.centreRange),
            shape: shape)
    }

    static func smallestEstimate(for fractal: Fractal, _ gpu: GPU) throws -> Float {
        try estimates(for: fractal, library: gpu.library, device: gpu.device, queue: gpu.queue).min() ?? 0
    }

    struct GPU {
        let device: MTLDevice
        let library: MTLLibrary
        let queue: MTLCommandQueue
        init() throws {
            device = try #require(MTLCreateSystemDefaultDevice())
            library = try device.makeDefaultLibrary(bundle: Bundle(for: BoundingBallToken.self))
            queue = try #require(device.makeCommandQueue())
        }
    }

    static func estimates(for fractal: Fractal, library: MTLLibrary, device: MTLDevice,
                          queue: MTLCommandQueue) throws -> [Float] {
        let function = try library.makeFunction(name: "boundingBallCheck",
                                              constantValues: PipelineKey(for: fractal).constantValues)
        let pipeline = try device.makeComputePipelineState(function: function)

        let count = pointsPerShell * shellCount
        let output = try #require(device.makeBuffer(length: count * MemoryLayout<Float>.stride,
                                                     options: .storageModeShared))
        let commandBuffer = try #require(queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        var uniforms = FractalUniforms(fractal)
        var points = UInt32(pointsPerShell)
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
        encoder.setBytes(&points, length: MemoryLayout<UInt32>.stride, index: 1)
        encoder.setBuffer(output, offset: 0, index: 2)
        encoder.dispatchThreads(MTLSize(width: count, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        let values = output.contents().bindMemory(to: Float.self, capacity: count)
        return Array(UnsafeBufferPointer(start: values, count: count))
    }
}

/// A small seeded random generator (SplitMix64, Vigna), so a failure repeats exactly.
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

private final class BoundingBallToken {}
