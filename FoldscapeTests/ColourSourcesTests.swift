import Metal
import Testing
@testable import Foldscape

/// The formula's colour output (colourSources in DistanceEstimate.h): the palette weight goes
/// all to the plane that mirrored the point most. With one iteration and two axis planes
/// (x and y, no transforms), a point is mirrored by a plane exactly when it is behind it.
@Suite(.tags(.gpu))
struct ColourSourcesTests {
    static let fractal = Fractal(iterations: 1, planes: [FoldPlane(normal: [1, 0, 0]), FoldPlane(normal: [0, 1, 0])],
                                 preTransform: FractalTransform(), postTransform: FractalTransform(),
                                 scale: 2, centre: [1, 1, 1], shape: BaseShape(size: 1))

    @Test func thePlaneThatMirroredThePointGetsItsColour() throws {
        let results = try Self.evaluate(at: [[-0.5, 0.3, 0.1], [0.5, -0.3, 0.1], [0.5, 0.3, 0.1], [-0.5, -0.3, 0.1]])
        #expect(results[0].weights == [1, 0, 0, 0, 0, 0, 0], "behind the x plane only")
        #expect(results[1].weights == [0, 1, 0, 0, 0, 0, 0], "behind the y plane only")
        #expect(results[2].weights == [0, 0, 0, 0, 0, 0, 0], "mirrored by neither: no palette colour")
        // Mirrored by both, equally: a tie goes to the first plane (documented in colourSources).
        #expect(results[3].weights == [1, 0, 0, 0, 0, 0, 0], "a tie goes to the first plane")
    }

    /// Fold-plane crease proximity is 0 right on a symmetry plane and rises smoothly away from it;
    /// soft plane blend splits equal-reflection ties evenly instead of winner-take-all.
    @Test func creaseProximityAndSoftPlaneBlendWork() throws {
        let results = try Self.evaluate(at: [[0.0, 0.5, 0.1], [0.05, 0.5, 0.1], [0.4, 0.5, 0.1]])
        #expect(results[0].crease < 1e-5, "point on x = 0 fold plane should have crease 0 (got \(results[0].crease))")
        #expect(results[1].crease > results[0].crease && results[2].crease > results[1].crease,
                "crease should increase away from the fold plane: \(results.map(\.crease))")

        let blended = try Self.evaluate(at: [[-0.5, -0.3, 0.1]], foldBlend: 0.5)[0].weights
        #expect(abs(blended[0] - 0.5) < 1e-5 && abs(blended[1] - 0.5) < 1e-5,
                "equal reflections with foldBlend > 0 should split evenly: \(blended)")

        // Tiny positive foldBlend must never produce NaN/inf under Metal fast-math, and unequal
        // reflections (tested across 2 iterations via a rotated fractal or falloff != 1) stay finite.
        let tiny = try Self.evaluate(at: [[-0.5, -0.3, 0.1]], foldBlend: 1e-9)[0].weights
        #expect(tiny.allSatisfy(\.isFinite) && abs(tiny[0] - 0.5) < 1e-5 && abs(tiny[1] - 0.5) < 1e-5,
                "tiny positive foldBlend stayed finite and symmetric: \(tiny)")

        // Unequal reflections with a 2-iteration fractal: at (-0.2, -0.7, 0.1), both planes mirror
        // on iteration 0 -> (0.2, 0.7, 0.1) -> scaled to (-0.6, +0.4, -0.8), so only plane 0
        // mirrors on iteration 1 -> reflections (1.5, 1.0) -> foldBlend > 0 blends smoothly (~0.87 / 0.13).
        var twoIter = Self.fractal
        twoIter.iterations = 2
        let unequal = try Self.evaluate(at: [[-0.2, -0.7, 0.1]], fractal: twoIter, falloff: 0.5, foldBlend: 0.5)[0].weights
        #expect(unequal.allSatisfy(\.isFinite) && unequal[0] > unequal[1] && unequal[1] > 0.05,
                "unequal reflections should blend smoothly without NaN: \(unequal)")
    }

    struct SourceSample {
        let weights: [Float]
        let trap: Float
        let cavity: Float
        let crease: Float
    }

    /// Evaluates `colourSources()` on the GPU for each point.
    static func evaluate(at points: [SIMD3<Float>], fractal: Fractal = Self.fractal,
                         falloff: Float = 1, foldBlend: Float = 0) throws -> [SourceSample] {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let library = try device.makeDefaultLibrary(bundle: Bundle(for: ColourSourcesToken.self))
        let queue = try #require(device.makeCommandQueue())
        let function = try library.makeFunction(name: "colourSourcesCheck",
                                              constantValues: PipelineKey(for: fractal).constantValues)
        let pipeline = try device.makeComputePipelineState(function: function)

        let stride = Int(MaxPaletteColours) + 3
        var input = points.map { SIMD4<Float>($0, 0) }
        var uniforms = FractalUniforms(fractal)
        var falloff = falloff
        var foldBlend = foldBlend
        let output = try #require(device.makeBuffer(length: points.count * stride * MemoryLayout<Float>.stride,
                                                     options: .storageModeShared))
        let commandBuffer = try #require(queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
        encoder.setBytes(&input, length: input.count * MemoryLayout<SIMD4<Float>>.stride, index: 1)
        encoder.setBytes(&falloff, length: MemoryLayout<Float>.stride, index: 2)
        encoder.setBytes(&foldBlend, length: MemoryLayout<Float>.stride, index: 3)
        encoder.setBuffer(output, offset: 0, index: 4)
        encoder.dispatchThreads(MTLSize(width: points.count, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: points.count, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        let values = output.contents().bindMemory(to: Float.self, capacity: points.count * stride)
        return (0..<points.count).map { p in
            let base = p * stride
            let w = (0..<Int(MaxPaletteColours)).map { values[base + $0] }
            return SourceSample(weights: w, trap: values[base + Int(MaxPaletteColours)],
                                cavity: values[base + Int(MaxPaletteColours) + 1],
                                crease: values[base + Int(MaxPaletteColours) + 2])
        }
    }
}

private final class ColourSourcesToken {}
