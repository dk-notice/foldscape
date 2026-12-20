import Metal
import Testing
@testable import Foldscape

/// `Fractal.usesExtendedStack` is a hand-kept list of the settings `DistanceEstimate.h` reads only
/// in kernels compiled with the `extendedStack` function constant (step 11b). A megastructure
/// option left off it would do nothing on a plain shape: the renderer would pick the plain kernel,
/// which never reads it. Starting from the plain reference shape, each fractal setting is changed
/// alone (to `EverySettingTests.changed`'s value), and the kernel the renderer picks must give
/// the same distances as the one with every option compiled in (step 40c-1).
@Suite(.tags(.gpu))
@MainActor
struct ExtendedStackTests {
    /// Points through the bounding ball (as multiples of its radius), inside and outside the
    /// shape: a seeded random spread.
    static let points: [SIMD4<Float>] = {
        var random = SplitMix64(seed: 40)
        return (0..<4096).map { _ in
            SIMD4(Float.random(in: -1...1, using: &random), Float.random(in: -1...1, using: &random),
                  Float.random(in: -1...1, using: &random), 0)
        }
    }()

    @Test func theKernelPickedForEachSettingAgreesWithTheExtendedOne() throws {
        let gpu = try BoundingBallTests.GPU()
        let base = Fractal.reference, source = EverySettingTests.changed.fractal
        #expect(base.usesExtendedStack == false, "the check needs a plain shape to start from")
        var differing: [String] = []
        for path in try EverySettingTests.settings(of: source).keys.sorted() {
            let fractal = try #require(try SettingReachesGPUTests.replacingSetting(at: path, in: base, from: source),
                                       "\(path): `Fractal.reference` needs a list as long as `changed`'s")
            let picked = PipelineKey(for: fractal)
            var extended = picked
            extended.extendedStack = true
            let a = try Self.estimates(for: fractal, key: picked, gpu), b = try Self.estimates(for: fractal, key: extended, gpu)
            // A forgotten option changes the shape, so many distances by far more than float
            // rounding; the two kernels may round a little differently.
            let mismatches = zip(a, b).count { abs($0 - $1) > 1e-4 * max(1, abs($1)) }
            if mismatches > 0 { differing.append("\(path) (\(mismatches) of \(a.count) points)") }
        }
        #expect(differing.isEmpty, """
            On a plain shape, changing these settings alone gives different distances in the kernel \
            the renderer picks than in the one with every megastructure option: add them to \
            `Fractal.usesExtendedStack`: \(differing)
            """)
    }

    /// The distance estimate at `points`, from the kernel compiled for `key`.
    static func estimates(for fractal: Fractal, key: PipelineKey, _ gpu: BoundingBallTests.GPU) throws -> [Float] {
        let function = try gpu.library.makeFunction(name: "extendedStackCheck", constantValues: key.constantValues)
        let pipeline = try gpu.device.makeComputePipelineState(function: function)
        let count = points.count
        let output = try #require(gpu.device.makeBuffer(length: count * MemoryLayout<Float>.stride,
                                                         options: .storageModeShared))
        let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        var uniforms = FractalUniforms(fractal)
        // A buffer, not setBytes: that takes at most 4 KB.
        let input = try #require(gpu.device.makeBuffer(bytes: points, length: count * MemoryLayout<SIMD4<Float>>.stride,
                                                        options: .storageModeShared))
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
}
