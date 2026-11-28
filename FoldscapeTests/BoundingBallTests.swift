import Metal
import Testing
@testable import Foldscape

/// The marcher only looks inside `boundingRadius()` (DistanceEstimate.h), so any part of the
/// shape outside it would be silently cut off. This samples the distance estimate on shells
/// at and beyond that radius, for random settings from the whole allowed range, and checks
/// that every sample is outside the shape (a positive estimate).
struct BoundingBallTests {
    static let pointsPerShell = 4096
    static let shellCount = 4

    @Test func shapeStaysInsideTheBoundingBall() throws {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let library = try device.makeDefaultLibrary(bundle: Bundle(for: BoundingBallToken.self))
        let queue = try #require(device.makeCommandQueue())
        var random = SplitMix64(seed: 4)

        for trial in 0..<40 {
            let fractal = Self.randomFractal(using: &random)
            let estimates = try Self.estimates(for: fractal, library: library, device: device, queue: queue)
            let smallest = estimates.min() ?? 0
            #expect(smallest > 0, "trial \(trial): an estimate of \(smallest) on or outside the ball, settings \(fractal)")
        }
    }

    /// A fractal drawn from the full ranges the model allows.
    static func randomFractal(using random: inout SplitMix64) -> Fractal {
        func value(_ range: ClosedRange<Double>) -> Double { Double.random(in: range, using: &random) }
        func vector(_ range: ClosedRange<Double>) -> SIMD3<Double> { [value(range), value(range), value(range)] }
        func transform() -> FractalTransform {
            FractalTransform(rotation: vector(FractalTransform.rotationRange),
                             translation: vector(FractalTransform.translationRange))
        }
        let planeCount = Int.random(in: Fractal.planeCountRange, using: &random)
        return Fractal(
            iterations: Int.random(in: Fractal.iterationRange, using: &random),
            planes: (0..<planeCount).map { _ in FoldPlane(normal: vector(-1...1)).normalized() },
            preTransform: transform(),
            postTransform: transform(),
            scale: value(Fractal.scaleRange),
            centre: vector(Fractal.centreRange),
            shapeSize: value(Fractal.shapeSizeRange))
    }

    static func estimates(for fractal: Fractal, library: MTLLibrary, device: MTLDevice,
                          queue: MTLCommandQueue) throws -> [Float] {
        let constants = MTLFunctionConstantValues()
        var iterations = UInt32(fractal.iterations)
        var planeCount = UInt32(fractal.planes.count)
        constants.setConstantValue(&iterations, type: .uint, index: Int(FunctionConstantIterations.rawValue))
        constants.setConstantValue(&planeCount, type: .uint, index: Int(FunctionConstantFoldPlaneCount.rawValue))
        let function = try library.makeFunction(name: "boundingBallCheck", constantValues: constants)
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
