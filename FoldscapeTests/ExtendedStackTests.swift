import Metal
import simd
import Testing
@testable import Foldscape

/// `Fractal.usesExtendedStack` is a hand-kept list of the settings `DistanceEstimate.h` reads only
/// in kernels compiled with the `extendedStack` function constant (step 11b). A megastructure
/// option left off it would do nothing on a plain shape: the renderer would pick the plain kernel,
/// which never reads it. Starting from the plain reference shape, each fractal setting is changed
/// alone (to `EverySettingTests.changed`'s value), and the kernel the renderer picks must give
/// the same distances as the one with every option compiled in (step 40c-1).
@Suite(.tags(.gpu))
nonisolated struct ExtendedStackTests {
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

    /// The Rounding tile scrubs only up to `BaseShape.roundingLimit` (step 69a-1): the shader
    /// must give the same shape for any rounding past it, and another just under it. A limit
    /// that drifts from the shader's caps would leave part of the tile dead, or cut it short.
    @Test func roundingPastItsLimitChangesNothing() throws {
        let gpu = try TestGPU()
        for kind in BaseShape.Kind.allCases where kind.usesRounding {
            var fractal = Fractal()
            fractal.iterations = 0
            fractal.shape = BaseShape(kind: kind, size: 0.6, thickness: 0.2, rounding: 0)
            let limit = fractal.shape.roundingLimit
            func estimates(rounding: Double) throws -> [Float] {
                fractal.shape.rounding = rounding
                return try Self.estimates(for: fractal, key: PipelineKey(for: fractal), gpu)
            }
            let atLimit = try estimates(rounding: limit)
            #expect(try estimates(rounding: limit + 0.3) == atLimit, "\(kind): rounding past the limit changed the shape")
            #expect(try estimates(rounding: limit * 0.7) != atLimit, "\(kind): rounding under the limit changed nothing")
        }
    }

    /// The sphere has no shader code of its own: the renderer sends it as a box rounded by its
    /// whole half-side (step 69d). The kernel the renderer picks must then measure a true ball,
    /// every point's distance from the middle less the radius. A change to that hand-off, to
    /// the rounded box's cap, or a sphere left on the plain kernel (which measures a sharp
    /// box) would show here.
    @Test func aSphereIsMeasuredAsATrueBall() throws {
        let gpu = try TestGPU()
        var fractal = Fractal()
        fractal.iterations = 0
        for radius in [BaseShape.sizeRange.lowerBound, 0.6, BaseShape.sizeRange.upperBound] {
            // A stored rounding is not the sphere's: it must not reach the shader.
            fractal.shape = BaseShape(kind: .sphere, size: radius, rounding: 0.05)
            let reach = FractalUniforms(fractal).boundingRadius
            let estimates = try Self.estimates(for: fractal, key: PipelineKey(for: fractal), gpu)
            let off = zip(Self.points, estimates).count { point, estimate in
                let ball = simd_length(SIMD3(point.x, point.y, point.z) * reach) - Float(radius)
                // The shader's own rounding grows with the distance, as in the test above.
                return abs(estimate - ball) > 1e-5 * max(1, abs(ball))
            }
            #expect(off == 0, "radius \(radius): \(off) of \(estimates.count) points are not a ball's distance")
        }
    }

    /// The distance estimate at `points` (this suite's own unless given), from the kernel
    /// compiled for `key`. Fails the test on an estimate that is not a number: the callers'
    /// comparisons (`<`, `max()`) pass one by.
    static func estimates(for fractal: Fractal, key: PipelineKey, _ gpu: TestGPU,
                          at points: [SIMD4<Float>] = points,
                          sourceLocation: SourceLocation = #_sourceLocation) throws -> [Float] {
        let kernel = try gpu.kernel("extendedStackCheck", key: key)
        let estimates: [Float] = try gpu.run(kernel, [.value(FractalUniforms(fractal)), .list(points)], width: points.count)
        #expect(estimates.allSatisfy { $0.isFinite }, "an estimate that is not a number", sourceLocation: sourceLocation)
        return estimates
    }
}
