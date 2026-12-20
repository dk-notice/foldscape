import Foundation
import Metal
import simd
import Testing
@testable import Foldscape

/// Smooth folding (step 53): optional C² mirror crease rounding on `Fractal.foldSmoothness`.
/// Guards loading defaults, clamping, Mixer/Timeline blending, Fractal Reset, pipeline gating,
/// bit-identity at 0, continuity at tiny smoothness, exact C² fillet geometry, GPU rendering
/// differences, and finite output across the full allowed range.
struct SmoothFoldingTests {
    @Test(.tags(.model)) func missingFoldSmoothnessDefaultsToZero() throws {
        let data = Data(#"{"iterations": 8, "scale": 2.0}"#.utf8)
        let decoded = try JSONDecoder().decode(Fractal.self, from: data)
        #expect(decoded.foldSmoothness == 0)
    }

    @Test(.tags(.model)) func clampingKeepsFoldSmoothnessInRange() {
        var negative = Fractal()
        negative.foldSmoothness = -0.5
        #expect(negative.clamped().foldSmoothness == 0)

        var huge = Fractal()
        huge.foldSmoothness = 99
        #expect(huge.clamped().foldSmoothness == Fractal.foldSmoothnessRange.upperBound)

        var nan = Fractal()
        nan.foldSmoothness = .nan
        #expect(nan.clamped().foldSmoothness == 0)
    }

    @Test(.tags(.model)) func blendingInterpolatesSmoothnessSmoothly() {
        let sharp = Fractal()
        var smooth = Fractal()
        smooth.foldSmoothness = 0.4
        let mid = Fractal.blend(sharp, smooth, 0.5)
        #expect(abs(mid.foldSmoothness - 0.2) < 1e-12)
        #expect(Fractal.blend(sharp, smooth, 0).foldSmoothness == 0)
        #expect(Fractal.blend(sharp, smooth, 1).foldSmoothness == 0.4)
    }

    @Test(.tags(.model)) func resetFractalRestoresFoldSmoothnessToZero() {
        var fractal = Fractal()
        fractal.foldSmoothness = 0.35
        fractal.boxFold = true
        let reset = fractal.withDefaults(.fractal)
        #expect(reset.foldSmoothness == 0)
        #expect(reset.boxFold == true)
    }

    @MainActor
    @Test(.tags(.gpu)) func smoothFoldingVisiblyRoundsShapeAndStaysFinite() throws {
        let sharp = SceneModel()
        var zeroed = sharp
        zeroed.fractal.foldSmoothness = 0.25
        zeroed.fractal.foldSmoothness = 0
        var tiny = sharp
        tiny.fractal.foldSmoothness = 0.001
        var smooth = sharp
        smooth.fractal.foldSmoothness = 0.2
        var extreme = sharp
        extreme.fractal.foldSmoothness = Fractal.foldSmoothnessRange.upperBound

        // (a) Pipeline function-constant gating: off at 0, on above 0.
        #expect(PipelineKey(for: sharp.fractal).smoothFolds == false)
        #expect(PipelineKey(for: zeroed.fractal).smoothFolds == false)
        #expect(PipelineKey(for: tiny.fractal).smoothFolds == true)
        #expect(PipelineKey(for: smooth.fractal).smoothFolds == true)

        // (b) Smoothness 0 renders bit-identical to default sharp folding AND even with the
        // `smoothFolds` function constant forced on at `foldSmoothness == 0`, the shader's
        // `if (smoothness > 0.0)` guard returns bit-identical distances across all 16,384 shell points.
        let sharpImage = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 16, scene: sharp, debugView: .shaded))
        let zeroedImage = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 16, scene: zeroed, debugView: .shaded))
        #expect(sharpImage.bytes == zeroedImage.bytes,
                "foldSmoothness == 0 must render bit-identical to default sharp folding")
        let gpu = try BoundingBallTests.GPU()
        let sharpEstimates = try BoundingBallTests.estimates(
            for: sharp.fractal, library: gpu.library, device: gpu.device, queue: gpu.queue)
        var forcedSmoothKey = PipelineKey(for: sharp.fractal)
        forcedSmoothKey.smoothFolds = true
        let forcedFn = try gpu.library.makeFunction(name: "boundingBallCheck",
                                                    constantValues: forcedSmoothKey.constantValues)
        let forcedPipeline = try gpu.device.makeComputePipelineState(function: forcedFn)
        let shellCount = BoundingBallTests.pointsPerShell * BoundingBallTests.shellCount
        let forcedOut = try #require(gpu.device.makeBuffer(
            length: shellCount * MemoryLayout<Float>.stride, options: .storageModeShared))
        let forcedCB = try #require(gpu.queue.makeCommandBuffer())
        let forcedEnc = try #require(forcedCB.makeComputeCommandEncoder())
        var uniforms = FractalUniforms(sharp.fractal)
        var points = UInt32(BoundingBallTests.pointsPerShell)
        forcedEnc.setComputePipelineState(forcedPipeline)
        forcedEnc.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
        forcedEnc.setBytes(&points, length: MemoryLayout<UInt32>.stride, index: 1)
        forcedEnc.setBuffer(forcedOut, offset: 0, index: 2)
        forcedEnc.dispatchThreads(MTLSize(width: shellCount, height: 1, depth: 1),
                                  threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        forcedEnc.endEncoding()
        forcedCB.commit()
        forcedCB.waitUntilCompleted()
        let forcedPtr = forcedOut.contents().bindMemory(to: Float.self, capacity: shellCount)
        let forcedEstimates = Array(UnsafeBufferPointer(start: forcedPtr, count: shellCount))
        #expect(forcedEstimates == sharpEstimates,
                "smoothFolds specialization at foldSmoothness == 0 must match sharp kernel bit-for-bit")

        // (c) Tiny smoothness (0.001) stays close to sharp on the deterministic Normals view
        // (and far closer to sharp than a visible 0.2 smoothing).
        let sharpNormals = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 1, scene: sharp, debugView: .normals))
        let tinyNormals = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 1, scene: tiny, debugView: .normals))
        let smoothNormals = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 1, scene: smooth, debugView: .normals))
        let tinyDiff = ImageComparison(sharpNormals, tinyNormals)
        let smoothNormalsDiff = ImageComparison(sharpNormals, smoothNormals)
        #expect(tinyDiff.meanDifference < 1.5,
                "tiny smoothness 0.001 should stay close to sharp normals (mean diff \(tinyDiff.meanDifference))")
        #expect(tinyDiff.meanDifference < smoothNormalsDiff.meanDifference * 0.1,
                "tiny smoothness (\(tinyDiff.meanDifference)) should be far closer to sharp than 0.2 (\(smoothNormalsDiff.meanDifference))")

        let smoothImage = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 16, scene: smooth, debugView: .shaded))
        let diff = ImageComparison(sharpImage, smoothImage)
        #expect(diff.meanDifference > 3.0, "expected smooth folding to visibly change the default shape (mean diff \(diff.meanDifference))")

        let extremeValues = ReferenceImageTests.renderer.renderAccumulation(
            width: 64, height: 64, samples: 4, scene: extreme, debugView: .shaded
        ).rgbaFloats()
        let nonFinite = extremeValues.count { !$0.isFinite }
        #expect(nonFinite == 0, "\(nonFinite) non-finite floats at max foldSmoothness")
    }

    /// (d) Verifies `DistanceEstimate.h`'s C² smooth-fold fillet directly: points with `|d| >= k`
    /// have zero fillet (`d >= k` untouched, `d <= -k` exact mirror), `d == 0` moves `k/3` along
    /// the normal, and interior points stay symmetric, tangential-preserving, and strictly contractive.
    @Test(.tags(.gpu)) func smoothFoldFilletMatchesFormulaAndStaysExactOutsideBand() throws {
        let gpu = try BoundingBallTests.GPU()
        let function = try #require(gpu.library.makeFunction(name: "smoothFoldCheck"))
        let pipeline = try gpu.device.makeComputePipelineState(function: function)

        let normal = simd_normalize(SIMD3<Float>(1, -2, 2))
        let tangent = simd_normalize(SIMD3<Float>(2, 1, 0))
        let offset: Float = 0.25
        var plane = SIMD4<Float>(normal.x, normal.y, normal.z, offset)
        var k: Float = 0.3

        let signedDistances: [Float] = [
            -2 * k, -k, -0.75 * k, -0.5 * k, -0.25 * k, 0,
            0.25 * k, 0.5 * k, 0.75 * k, k, 2 * k,
        ]
        let inputPoints: [SIMD4<Float>] = signedDistances.enumerated().map { idx, d in
            let tangentShift = Float(idx - 5) * 0.17
            let p = normal * (offset + d) + tangent * tangentShift
            return SIMD4<Float>(p.x, p.y, p.z, 0)
        }

        let count = inputPoints.count
        let inBuffer = try #require(gpu.device.makeBuffer(
            bytes: inputPoints, length: count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared))
        let outBuffer = try #require(gpu.device.makeBuffer(
            length: count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared))
        let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&plane, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
        encoder.setBytes(&k, length: MemoryLayout<Float>.stride, index: 1)
        encoder.setBuffer(inBuffer, offset: 0, index: 2)
        encoder.setBuffer(outBuffer, offset: 0, index: 3)
        encoder.dispatchThreads(MTLSize(width: count, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: count, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        let ptr = outBuffer.contents().bindMemory(to: SIMD4<Float>.self, capacity: count)
        let folded = Array(UnsafeBufferPointer(start: ptr, count: count))

        for i in 0..<count {
            let d = signedDistances[i]
            let p = SIMD3<Float>(inputPoints[i].x, inputPoints[i].y, inputPoints[i].z)
            let q = SIMD3<Float>(folded[i].x, folded[i].y, folded[i].z)

            if d >= k {
                #expect(simd_distance(q, p) < 1e-6, "d = \(d) >= k should leave point untouched")
            } else if d <= -k {
                let sharpMirror = p - 2 * d * normal
                #expect(simd_distance(q, sharpMirror) < 1e-6, "d = \(d) <= -k should match exact sharp mirror")
            } else if d == 0 {
                let expected = p + (k / 3) * normal
                #expect(simd_distance(q, expected) < 1e-6, "d = 0 should move by k/3 along normal")
            } else {
                let u = max(1 - abs(d) / k, 0)
                let fillet = (k / 3) * u * u * u
                let expected = p + (fillet - 2 * min(0, d)) * normal
                #expect(simd_distance(q, expected) < 1e-6, "d = \(d) fillet mismatch")
            }
        }

        // Contractiveness across the band: |Δd'| <= |Δd| for every adjacent pair.
        let foldedDistances = folded.map { simd_dot(SIMD3($0.x, $0.y, $0.z), normal) - offset }
        for i in 1..<count {
            let deltaIn = abs(signedDistances[i] - signedDistances[i - 1])
            let deltaOut = abs(foldedDistances[i] - foldedDistances[i - 1])
            #expect(deltaOut <= deltaIn + 1e-5,
                    "smoothFold stretched distance between d=\(signedDistances[i - 1]) and d=\(signedDistances[i])")
        }
    }
}
