import Foundation
import Metal
import simd
import Testing
@testable import Foldscape

/// Step 59: conditional-Z Menger fold (Knighty's Menger3), interleaved mid-fold transforms
/// (rotation + plane-list splitting), and two-stage per-iteration hybrid schedules.
@Suite(.tags(.gpu))
@MainActor
struct MengerAndScheduleTests {
    /// Evaluates `distanceEstimate()` on the GPU at `points` (in fractal space, not scaled by
    /// bounding radius) using the exact kernel `PipelineKey(for: fractal)` picks.
    private static func distances(at points: [SIMD4<Float>], for fractal: Fractal,
                                  _ gpu: BoundingBallTests.GPU) throws -> [Float] {
        let key = PipelineKey(for: fractal)
        let function = try gpu.library.makeFunction(name: "extendedStackCheck", constantValues: key.constantValues)
        let pipeline = try gpu.device.makeComputePipelineState(function: function)
        let count = points.count
        // `extendedStackCheck` multiplies input points by `boundingRadius()`, so divide it back out
        // to query exact fractal-space coordinates.
        let r = Float(fractal.estimatedBoundingRadius)
        let scaled = points.map { SIMD4<Float>($0.x / r, $0.y / r, $0.z / r, 0) }
        let input = try #require(gpu.device.makeBuffer(bytes: scaled, length: count * MemoryLayout<SIMD4<Float>>.stride,
                                                       options: .storageModeShared))
        let output = try #require(gpu.device.makeBuffer(length: count * MemoryLayout<Float>.stride,
                                                        options: .storageModeShared))
        let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        var uniforms = FractalUniforms(fractal)
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
        encoder.setBuffer(input, offset: 0, index: 1)
        encoder.setBuffer(output, offset: 0, index: 2)
        encoder.dispatchThreads(MTLSize(width: count, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: min(count, 64), height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        let values = output.contents().bindMemory(to: Float.self, capacity: count)
        return Array(UnsafeBufferPointer(start: values, count: count))
    }

    /// Canonical Menger sponge: octahedral planes, scale 3, centre (1, 1, 1), box half-size 1,
    /// Menger fold on at split 0.5. Corners (0.95, 0.95, 0.95) and edge midpoints (0.95, 0.95, 0)
    /// must be solid (inside, d < 0), while face centers (0.95, 0, 0) and the origin (0, 0, 0)
    /// must be punched out (outside, d > 0). Without Menger fold, edge midpoints are punched out.
    @Test func mengerFoldCarvesCanonicalMengerSpongeTunnels() throws {
        let gpu = try BoundingBallTests.GPU()
        var menger = Fractal().withSymmetry(.octahedral, centreAt: .vertex)
        menger.iterations = 5
        menger.scale = 3
        menger.centre = [1, 1, 1]
        menger.shape = BaseShape(size: 1)
        menger.mengerFold = true
        menger.mengerOffset = 0.5

        var plain = menger
        plain.mengerFold = false

        let probePoints: [SIMD4<Float>] = [
            SIMD4(0.95, 0.95, 0.95, 0),  // 0: corner — inside both
            SIMD4(0.95, 0.95, 0.0, 0),   // 1: edge midpoint — inside Menger, outside plain Cantor dust
            SIMD4(0.95, 0.0, 0.0, 0),    // 2: face tunnel — outside Menger
            SIMD4(0.0, 0.0, 0.0, 0),     // 3: central cavity — outside Menger
        ]
        let dMenger = try Self.distances(at: probePoints, for: menger, gpu)
        let dPlain = try Self.distances(at: probePoints, for: plain, gpu)

        #expect(dMenger[0] < 0, "corner must be inside the Menger sponge (got \(dMenger[0]))")
        #expect(dMenger[1] < 0, "edge midpoint must be solid inside the Menger sponge (got \(dMenger[1]))")
        #expect(dMenger[2] > 0.1, "face center must be punched out (got \(dMenger[2]))")
        #expect(dMenger[3] > 0.1, "center tunnel must be punched out (got \(dMenger[3]))")
        #expect(dPlain[1] > 0.1, "without Menger fold, edge midpoint is empty Cantor dust (got \(dPlain[1]))")
    }

    /// Menger split stays continuous down to 0 (no jump between `offset == 0` and `offset == 1e-4`).
    @Test func mengerSplitIsContinuousAtZero() throws {
        let gpu = try BoundingBallTests.GPU()
        var atZero = Fractal().withSymmetry(.octahedral, centreAt: .vertex)
        atZero.iterations = 6
        atZero.scale = 3
        atZero.centre = [1, 1, 1]
        atZero.mengerFold = true
        atZero.mengerOffset = 0
        var nearZero = atZero
        nearZero.mengerOffset = 1e-4

        let a = try ExtendedStackTests.estimates(for: atZero, key: PipelineKey(for: atZero), gpu)
        let b = try ExtendedStackTests.estimates(for: nearZero, key: PipelineKey(for: nearZero), gpu)
        let maxDiff = zip(a, b).map { abs($0 - $1) }.max() ?? 0
        #expect(maxDiff < 5e-3, "mengerOffset jumped discontinuously at 0 (max diff \(maxDiff))")
    }

    /// Interleaved mid-fold split (`midFoldSplit > 0`) with a rotation between subsets produces a
    /// distinct geometry from both plain folding and Repeat-all (`midFoldSplit == 0`).
    @Test func splitMidFoldWithRotationChangesGeometry() throws {
        let gpu = try BoundingBallTests.GPU()
        var plain = Fractal().withSymmetry(.octahedral, centreAt: .vertex)
        plain.iterations = 6
        plain.scale = 2.2
        plain.centre = [1, 1, 1]

        var split = plain
        split.foldsTwice = true
        split.midFoldSplit = 3
        split.rotateBetweenFolds = [20, -15, 10]

        var repeatAll = split
        repeatAll.midFoldSplit = 0

        let dPlain = try ExtendedStackTests.estimates(for: plain, key: PipelineKey(for: plain), gpu)
        let dSplit = try ExtendedStackTests.estimates(for: split, key: PipelineKey(for: split), gpu)
        let dRepeat = try ExtendedStackTests.estimates(for: repeatAll, key: PipelineKey(for: repeatAll), gpu)

        let diffPlain = zip(dPlain, dSplit).count { abs($0 - $1) > 1e-3 }
        let diffRepeat = zip(dRepeat, dSplit).count { abs($0 - $1) > 1e-3 }
        #expect(diffPlain > 500, "split mid-fold should visibly reshape the fractal (only \(diffPlain) points changed)")
        #expect(diffRepeat > 500, "split mid-fold should differ from Repeat-all (only \(diffRepeat) points changed)")
    }

    /// When a hybrid schedule repeats the exact same fold, scale, center, and flags as the main
    /// fractal, its distance estimates match the unscheduled fractal (verifying running scale
    /// tracking and fold dispatch introduce zero drift). Changing detail scale or fold then reshapes it.
    @Test func hybridScheduleMatchesMainWhenIdenticalAndChangesWhenOverridden() throws {
        let gpu = try BoundingBallTests.GPU()
        let base = Fractal()
        var matching = base
        matching.schedule = IterationSchedule(
            isEnabled: true,
            startIteration: 4,
            fold: .same,
            scale: base.scale,
            centre: base.centre,
            mengerFold: base.mengerFold,
            boxFold: base.boxFold,
            sphereFold: base.sphereFold
        )
        // `extendedStackCheck` multiplies points by `boundingRadius()`, so compare in fractal space.
        let samplePoints = Array(ExtendedStackTests.points.prefix(512))
        let dBase = try Self.distances(at: samplePoints, for: base, gpu)
        let dMatch = try Self.distances(at: samplePoints, for: matching, gpu)
        let maxDrift = zip(dBase, dMatch).map { abs($0 - $1) }.max() ?? 0
        #expect(maxDrift < 1e-4, "matching hybrid schedule drifted from main fractal by \(maxDrift)")

        var hybrid = matching
        hybrid.schedule.fold = .octahedral
        hybrid.schedule.scale = 2.0
        hybrid.schedule.centre = [1, 1, 1]
        hybrid.schedule.mengerFold = true
        let dHybrid = try Self.distances(at: samplePoints, for: hybrid, gpu)
        let changed = zip(dBase, dHybrid).count { abs($0 - $1) > 1e-3 }
        #expect(changed > 200, "hybrid detail recipe should change the fractal (only \(changed) points changed)")
    }

    /// Older files lacking Step 59's keys decode with Menger fold, mid-fold split/rotation, and
    /// Hybrid Schedule off/default, and out-of-range values clamp cleanly.
    @Test func legacyDecodeAndClampingWorkCleanly() throws {
        let minimalJSON = Data(#"{"iterations": 6, "scale": 2.0}"#.utf8)
        let decoded = try JSONDecoder().decode(Fractal.self, from: minimalJSON).clamped()
        #expect(decoded.mengerFold == false)
        #expect(decoded.mengerOffset == 0.5)
        #expect(decoded.midFoldSplit == 0)
        #expect(decoded.rotateBetweenFolds == .zero)
        #expect(decoded.schedule == IterationSchedule())

        var wild = Fractal()
        wild.mengerOffset = 99
        wild.midFoldSplit = 99  // exceeds default 3 icosahedral planes
        wild.rotateBetweenFolds = [500, -500, 999]
        wild.schedule.startIteration = 99
        wild.schedule.scale = 0.2
        wild.schedule.centre = [10, -10, 5]
        let clamped = wild.clamped()
        #expect(clamped.mengerOffset == 1)
        #expect(clamped.midFoldSplit == wild.planes.count - 1)
        #expect(clamped.rotateBetweenFolds == [180, -180, 180])
        #expect(clamped.schedule.startIteration == IterationSchedule.startIterationRange.upperBound)
        #expect(clamped.schedule.scale == Fractal.scaleRange.lowerBound)
        #expect(clamped.schedule.centre == [2, -2, 2])

        let unknownFoldJSON = Data(#"{"schedule": {"isEnabled": true, "fold": "dodecahedral"}}"#.utf8)
        let unknownFold = try JSONDecoder().decode(Fractal.self, from: unknownFoldJSON).clamped()
        #expect(unknownFold.schedule.isEnabled == true)
        #expect(unknownFold.schedule.fold == .same)
    }

    /// Blending an unscheduled fractal toward a scheduled one eases detail scale and center from
    /// the off end's main scale and center, grows a detail-only sphere fold smoothly from radii 0
    /// (never popping with the off end's unused defaults), and stays symmetric under Swap A and B.
    @Test func hybridScheduleBlendIsContinuousAndSwapSymmetric() {
        var a = Fractal()
        a.scale = 2.0
        a.centre = [0.5, 0.5, 0.5]
        a.schedule.isEnabled = false
        a.sphereFold = false
        a.sphereInnerRadius = 0.5
        a.sphereOuterRadius = 1.0

        var b = a
        b.sphereInnerRadius = 0.4
        b.sphereOuterRadius = 1.2
        b.mengerOffset = 0.3
        b.schedule = IterationSchedule(isEnabled: true, startIteration: 4, fold: .same,
                                       scale: 3.0, centre: [1.5, 1.5, 1.5], mengerFold: true,
                                       boxFold: false, sphereFold: true)

        #expect(Fractal.blend(a, b, 0).schedule.isEnabled == false)
        #expect(Fractal.blend(a, b, 1).schedule == b.schedule)

        let quarterAB = Fractal.blend(a, b, 0.25)
        let threeQuarterBA = Fractal.blend(b, a, 0.75)
        #expect(quarterAB.schedule.isEnabled == true)
        #expect(abs(quarterAB.schedule.scale - 2.25) < 1e-9)
        #expect(simd_distance(quarterAB.schedule.centre, [0.75, 0.75, 0.75]) < 1e-9)
        // Detail-only sphere fold fades in from 0 rather than A's unused defaults (0.5, 1.0).
        #expect(abs(quarterAB.sphereInnerRadius - 0.1) < 1e-9)
        #expect(abs(quarterAB.sphereOuterRadius - 0.3) < 1e-9)
        // Detail-only Menger fold takes B's split rather than blending with A's unused default.
        #expect(abs(quarterAB.mengerOffset - 0.3) < 1e-9)
        #expect(quarterAB.schedule.isEnabled == threeQuarterBA.schedule.isEnabled)
        #expect(abs(quarterAB.schedule.scale - threeQuarterBA.schedule.scale) < 1e-9)
        #expect(simd_distance(quarterAB.schedule.centre, threeQuarterBA.schedule.centre) < 1e-9)
        #expect(abs(quarterAB.sphereInnerRadius - threeQuarterBA.sphereInnerRadius) < 1e-9)
        #expect(abs(quarterAB.sphereOuterRadius - threeQuarterBA.sphereOuterRadius) < 1e-9)
        #expect(abs(quarterAB.mengerOffset - threeQuarterBA.mengerOffset) < 1e-9)
        #expect(quarterAB.schedule.startIteration == threeQuarterBA.schedule.startIteration)
        #expect(quarterAB.schedule.fold == threeQuarterBA.schedule.fold)

        // When both schedules are enabled and only one enables detail `sphereFold`, it stays on
        // from t > 0 so radii ramp smoothly from 0 instead of popping on at 50 %.
        var sA = a
        sA.schedule = IterationSchedule(isEnabled: true, startIteration: 3, fold: .same,
                                        scale: 2.0, centre: [0.5, 0.5, 0.5], sphereFold: false)
        let earlyBoth = Fractal.blend(sA, b, 0.25)
        #expect(earlyBoth.schedule.sphereFold == true)
        #expect(abs(earlyBoth.sphereOuterRadius - 0.3) < 1e-9)
    }

    /// Evaluates GPU `boundingRadius(fractal)` via `boundingRadiusCheck`.
    private static func gpuBoundingRadius(for fractal: Fractal, _ gpu: BoundingBallTests.GPU) throws -> Float {
        let key = PipelineKey(for: fractal)
        let function = try gpu.library.makeFunction(name: "boundingRadiusCheck", constantValues: key.constantValues)
        let pipeline = try gpu.device.makeComputePipelineState(function: function)
        let output = try #require(gpu.device.makeBuffer(length: MemoryLayout<Float>.stride, options: .storageModeShared))
        let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        var uniforms = FractalUniforms(fractal)
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
        encoder.setBuffer(output, offset: 0, index: 1)
        encoder.dispatchThreads(MTLSize(width: 1, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: 1, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        return output.contents().bindMemory(to: Float.self, capacity: 1).pointee
    }

    /// `Fractal.estimatedBoundingRadius` on the CPU must match GPU `boundingRadius()` across
    /// Menger fold, split mid-fold, smooth folding, 4D Slice, Scale 1, `iterations == 0`, and Hybrid Schedule.
    @Test func cpuEstimatedBoundingRadiusMatchesGPU() throws {
        let gpu = try BoundingBallTests.GPU()
        var hybrid3D = Fractal().withSymmetry(.octahedral, centreAt: .vertex)
        hybrid3D.scale = 1.0
        hybrid3D.foldsTwice = true
        hybrid3D.midFoldSplit = 3
        hybrid3D.shiftBetweenFolds = [0.2, -0.1, 0.15]
        hybrid3D.foldSmoothness = 0.2
        hybrid3D.mengerFold = true
        hybrid3D.schedule = IterationSchedule(isEnabled: true, startIteration: 3, fold: .icosahedral,
                                              scale: 2.6, centre: [1.2, 0.4, 0.9], mengerFold: true, boxFold: true)
        var hybrid4D = hybrid3D
        hybrid4D.slice4D = Slice4D(isEnabled: true, foldAngle: 45, sliceW: 0.2, centreW: 0.6)
        var hybridSameFold = hybrid3D
        hybridSameFold.schedule.fold = .same
        var zeroIterations = hybrid3D
        zeroIterations.iterations = 0
        var mengerSmooth = Fractal().withSymmetry(.octahedral, centreAt: .vertex)
        mengerSmooth.mengerFold = true
        mengerSmooth.foldSmoothness = 0.3

        for (label, fractal) in [("hybrid3D", hybrid3D), ("hybrid4D", hybrid4D),
                                 ("hybridSameFold", hybridSameFold), ("zeroIterations", zeroIterations),
                                 ("mengerSmooth", mengerSmooth)] {
            let gpuR = try Self.gpuBoundingRadius(for: fractal, gpu)
            let cpuR = Float(fractal.estimatedBoundingRadius)
            #expect(abs(cpuR - gpuR) < 1e-4 * max(1, gpuR),
                    "\(label): CPU estimatedBoundingRadius (\(cpuR)) disagreed with GPU boundingRadius (\(gpuR))")
        }
    }

    /// Shaded renders with `Creases` gradient and `Planes` coloring exercise `trackCrease = true`
    /// and `foldDetailOnce()` reflection wrapping (6-plane Octahedral detail over 3-plane Icosahedral
    /// main) in both 3D and 4D, producing finite pixels distinct from the base scene.
    @Test func shadedCreaseAndPlaneColoringWorkIn3DAnd4D() {
        let renderer = ReferenceImageTests.renderer
        var base = SceneModel()
        base.material.gradientSource = .crease
        let baseImg = PixelImage(texture: renderer.renderOffscreen(width: 32, height: 32, samples: 1,
                                                                   scene: base, debugView: .shaded))

        var hybridCrease = base
        hybridCrease.fractal.foldsTwice = true
        hybridCrease.fractal.midFoldSplit = 1
        hybridCrease.fractal.rotateBetweenFolds = [-15, 10, 0]
        hybridCrease.fractal.mengerFold = true
        hybridCrease.fractal.schedule = IterationSchedule(isEnabled: true, startIteration: 3, fold: .octahedral,
                                                          scale: 2.4, centre: [1, 1, 1], mengerFold: true)

        var hybridPlanes4D = hybridCrease
        hybridPlanes4D.material.gradientAmount = 0
        hybridPlanes4D.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 60)

        for (label, scene) in [("3D hybrid crease", hybridCrease), ("4D hybrid planes", hybridPlanes4D)] {
            let img = PixelImage(texture: renderer.renderOffscreen(width: 32, height: 32, samples: 1,
                                                                   scene: scene, debugView: .shaded))
            let diff = zip(baseImg.bytes, img.bytes).count { abs(Int($0) - Int($1)) > 2 }
            #expect(diff > 100, "\(label) should render visibly distinct from base scene (only \(diff) bytes differed)")
        }
    }
}
