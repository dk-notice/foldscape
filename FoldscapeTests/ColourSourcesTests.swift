import Metal
import simd
import Testing
@testable import Foldscape

/// The formula's colour output (colourSources in DistanceEstimate.h): crease proximity and
/// Space Warp colour/shape parity.
@Suite(.tags(.gpu))
struct ColourSourcesTests {
    static let fractal = Fractal(iterations: 1, planes: [FoldPlane(normal: [1, 0, 0]), FoldPlane(normal: [0, 1, 0])],
                                 preTransform: FractalTransform(), postTransform: FractalTransform(),
                                 scale: 2, centre: [1, 1, 1], shape: BaseShape(size: 1))

    /// Fold-plane crease proximity is 0 right on a symmetry plane and rises smoothly away from it.
    @Test func creaseProximityAndSoftPlaneBlendWork() throws {
        let results = try Self.evaluate(at: [[0.0, 0.5, 0.1], [0.05, 0.5, 0.1], [0.4, 0.5, 0.1]])
        #expect(results[0].crease < 1e-5, "point on x = 0 fold plane should have crease 0 (got \(results[0].crease))")
        #expect(results[1].crease > results[0].crease && results[2].crease > results[1].crease,
                "crease should increase away from the fold plane: \(results.map(\.crease))")
    }

    /// The Space Warps are written out twice in DistanceEstimate.h: once for the shape
    /// (distanceEstimateCore) and once for its colours (colourSources). Both must carry a point to the
    /// same place, or a warped shape wears the wrong colours. So with each warp on, a point has the
    /// colours of the point it is carried to, worked out here, on the shape without the warp, and is
    /// inside the warped shape exactly when that point is inside the plain one.
    @Test func aWarpedPointHasTheColoursAndShapeOfItsUnwarpedImage() throws {
        var plain = Fractal.reference
        plain.iterations = 3
        plain.preTransform.translation = [0.3, -0.2, 0.1]  // nothing symmetric to hide a wrong turn
        var mirrored = SpaceWarp(), turned = SpaceWarp(), inverted = SpaceWarp()
        mirrored.repeatMode = .mirror
        mirrored.repeatY = true
        mirrored.repeatSpacing = [2.5, 3, 3.5]
        turned.twist = 50
        turned.bend = 30
        inverted.inversionEnabled = true
        inverted.inversionCenter = [0.4, -1.8, 0.3]
        inverted.inversionRadius = 1.7
        var all = mirrored
        all.twist = turned.twist
        all.bend = turned.bend
        all.warpAxis = .z
        all.inversionEnabled = true
        all.inversionCenter = inverted.inversionCenter
        all.inversionRadius = inverted.inversionRadius

        var random = SplitMix64(seed: 910)
        for (label, warp) in [("mirror", mirrored), ("twist + bend", turned),
                              ("inversion", inverted), ("all together", all)] {
            let extent = warp.isTiled ? 6.0 : 1.5
            let points = (0..<240).map { _ in
                SIMD3(Double.random(in: -extent...extent, using: &random), Double.random(in: -extent...extent, using: &random),
                      Double.random(in: -extent...extent, using: &random))
            }
            var warped = plain
            warped.warp = warp
            let seen = try Self.evaluate(at: points.map { SIMD3<Float>($0) }, fractal: warped)
            let image = try Self.evaluate(at: points.map { SIMD3<Float>(Self.unwarped($0, warp)) }, fractal: plain)
            let pairs = Array(zip(seen, image))
            let wrongColours = pairs.count { a, b in
                abs(a.orbit - b.orbit) > 1e-3 || abs(a.cavity - b.cavity) > 1e-3
                    || abs(a.crease - b.crease) > 1e-2
            }
            // On the surface itself rounding decides the side, so points right at it don't count.
            let clear = pairs.filter { abs($0.0.distance) > 1e-4 && abs($0.1.distance) > 1e-4 }
            let wrongSide = clear.count { ($0.0.distance < 0) != ($0.1.distance < 0) }
            // One point in 240 may sit on a fold plane, where rounding picks the plane.
            #expect(wrongColours <= 1, "\(label): \(wrongColours) of \(pairs.count) points have other colours than their image")
            #expect(wrongSide <= 1, "\(label): \(wrongSide) of \(clear.count) points are inside where their image isn't, or the reverse")
            let inside = clear.count { $0.1.distance < 0 }
            #expect(inside > 10 && inside < clear.count - 10, "\(label): the points must fall on both sides, \(inside) are inside")
        }
    }

    /// Where the Space Warp carries a point: repeat, then twist, then bend, then inversion.
    static func unwarped(_ p: SIMD3<Double>, _ warp: SpaceWarp) -> SIMD3<Double> {
        var q = p
        let repeats = [warp.repeatX, warp.repeatY, warp.repeatZ]
        for i in 0..<3 where warp.isTiled && repeats[i] {
            let s = warp.repeatSpacing[i], cell = (q[i] / s).rounded()
            q[i] -= cell * s
            if Int(cell) % 2 != 0 { q[i] = -q[i] }  // every other copy is mirrored
        }
        // The warp axis, then the two across it in x, y, z order.
        let a = Int(warp.warpAxis.index), u = a == 0 ? 1 : 0, v = a == 2 ? 1 : 2
        let twist = warp.twist * .pi / 180 * q[a]
        (q[u], q[v]) = (cos(twist) * q[u] - sin(twist) * q[v], sin(twist) * q[u] + cos(twist) * q[v])
        let bend = warp.bend * .pi / 180 * q[a]
        (q[u], q[a]) = (cos(bend) * q[u] - sin(bend) * q[a], sin(bend) * q[u] + cos(bend) * q[a])
        if warp.inversionEnabled {
            let offset = q - warp.inversionCenter
            q = warp.inversionCenter + offset * (warp.inversionRadius * warp.inversionRadius / simd_length_squared(offset))
        }
        return q
    }

    struct SourceSample {
        let orbit: Float
        let cavity: Float
        let crease: Float
        let distance: Float
    }

    /// Evaluates `colourSources()` on the GPU for each point.
    static func evaluate(at points: [SIMD3<Float>], fractal: Fractal = Self.fractal) throws -> [SourceSample] {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let library = try device.makeDefaultLibrary(bundle: Bundle(for: ColourSourcesToken.self))
        let queue = try #require(device.makeCommandQueue())
        let function = try library.makeFunction(name: "colourSourcesCheck",
                                              constantValues: PipelineKey(for: fractal).constantValues)
        let pipeline = try device.makeComputePipelineState(function: function)

        let stride = 4
        var input = points.map { SIMD4<Float>($0, 0) }
        var uniforms = FractalUniforms(fractal)
        let output = try #require(device.makeBuffer(length: points.count * stride * MemoryLayout<Float>.stride,
                                                     options: .storageModeShared))
        let commandBuffer = try #require(queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
        encoder.setBytes(&input, length: input.count * MemoryLayout<SIMD4<Float>>.stride, index: 1)
        encoder.setBuffer(output, offset: 0, index: 2)
        encoder.dispatchThreads(MTLSize(width: points.count, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: points.count, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        let values = output.contents().bindMemory(to: Float.self, capacity: points.count * stride)
        return (0..<points.count).map { p in
            let base = p * stride
            return SourceSample(orbit: values[base], cavity: values[base + 1],
                                crease: values[base + 2], distance: values[base + 3])
        }
    }
}

private final class ColourSourcesToken {}
