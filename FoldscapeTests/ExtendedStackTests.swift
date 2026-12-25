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
        let gpu = try TestGPU()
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
    static func estimates(for fractal: Fractal, key: PipelineKey, _ gpu: TestGPU) throws -> [Float] {
        let kernel = try gpu.kernel("extendedStackCheck", constants: key.constantValues)
        return try gpu.run(kernel, [.value(FractalUniforms(fractal)), .list(points)], width: points.count)
    }
}
