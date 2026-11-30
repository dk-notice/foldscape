import Metal
import Testing
@testable import Foldscape

/// The formula's colour output (colourSources in DistanceEstimate.h): the palette weight goes
/// all to the plane that mirrored the point most. With one iteration and two axis planes
/// (x and y, no transforms), a point is mirrored by a plane exactly when it is behind it.
struct ColourSourcesTests {
    static let fractal = Fractal(iterations: 1, planes: [FoldPlane(normal: [1, 0, 0]), FoldPlane(normal: [0, 1, 0])],
                                 preTransform: FractalTransform(), postTransform: FractalTransform(),
                                 scale: 2, centre: [1, 1, 1], shape: BaseShape(size: 1))

    @Test func thePlaneThatMirroredThePointGetsItsColour() throws {
        let weights = try Self.weights(at: [[-0.5, 0.3, 0.1], [0.5, -0.3, 0.1], [0.5, 0.3, 0.1], [-0.5, -0.3, 0.1]])
        #expect(weights[0] == [1, 0, 0, 0, 0, 0, 0], "behind the x plane only")
        #expect(weights[1] == [0, 1, 0, 0, 0, 0, 0], "behind the y plane only")
        #expect(weights[2] == [0, 0, 0, 0, 0, 0, 0], "mirrored by neither: no palette colour")
        // Mirrored by both, equally: a tie goes to the first plane (documented in colourSources).
        #expect(weights[3] == [1, 0, 0, 0, 0, 0, 0], "a tie goes to the first plane")
    }

    /// Each point's seven palette weights.
    static func weights(at points: [SIMD3<Float>], falloff: Float = 1) throws -> [[Float]] {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let library = try device.makeDefaultLibrary(bundle: Bundle(for: ColourSourcesToken.self))
        let queue = try #require(device.makeCommandQueue())
        let constants = MTLFunctionConstantValues()
        var iterations = UInt32(fractal.iterations)
        var planeCount = UInt32(fractal.planes.count)
        constants.setConstantValue(&iterations, type: .uint, index: Int(FunctionConstantIterations.rawValue))
        constants.setConstantValue(&planeCount, type: .uint, index: Int(FunctionConstantFoldPlaneCount.rawValue))
        let function = try library.makeFunction(name: "colourSourcesCheck", constantValues: constants)
        let pipeline = try device.makeComputePipelineState(function: function)

        let stride = Int(MaxPaletteColours) + 1
        var input = points.map { SIMD4<Float>($0, 0) }
        var uniforms = FractalUniforms(fractal)
        var falloff = falloff
        let output = try #require(device.makeBuffer(length: points.count * stride * MemoryLayout<Float>.stride,
                                                     options: .storageModeShared))
        let commandBuffer = try #require(queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&uniforms, length: MemoryLayout<FractalUniforms>.stride, index: 0)
        encoder.setBytes(&input, length: input.count * MemoryLayout<SIMD4<Float>>.stride, index: 1)
        encoder.setBytes(&falloff, length: MemoryLayout<Float>.stride, index: 2)
        encoder.setBuffer(output, offset: 0, index: 3)
        encoder.dispatchThreads(MTLSize(width: points.count, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: points.count, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        let values = output.contents().bindMemory(to: Float.self, capacity: points.count * stride)
        return (0..<points.count).map { p in (0..<Int(MaxPaletteColours)).map { values[p * stride + $0] } }
    }
}

private final class ColourSourcesToken {}
