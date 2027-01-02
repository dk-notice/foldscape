import Foundation
import simd
import Testing
@testable import Foldscape

/// Step 89: how a subsurface walk leaves the solid with Directionality (`sssExitDirection()`
/// and `sssExitShare()` in `Shaders/PathTracer.h`). The first draws the direction the path
/// goes on in, which is how the sky's light is taken; the second says how much of a light is
/// taken. They must describe the same spread, or a surface lit by a lamp and one lit by the
/// sky would not match. `FurnaceTests` can't see it: its sun is off, so it only follows the
/// direction drawn. (The step's first trial lost up to 45 % of a light this way.)
@Suite(.tags(.gpu))
nonisolated struct SubsurfaceExitTests {
    /// Headings from square to the surface down to skimming it and pointing back in, at low,
    /// middle and the highest Directionality.
    static let cases: [SIMD4<Float>] = {
        let headings: [SIMD3<Float>] = [[0, 0, 1], [0.5, 0, 0.87], [0.9, 0.2, 0.4], [1, 0, 0.05], [0.6, 0, -0.8]]
        return headings.flatMap { h in [Float(0.1), 0.5, 0.9].map { SIMD4(h.x, h.y, h.z, $0) } }
    }()

    @Test func aLightAndTheSkyAreTakenInTheSameProportion() throws {
        let gpu = try TestGPU()
        let written: [SIMD4<Float>] = try gpu.run(try gpu.kernel("subsurfaceExitCheck"), [.list(Self.cases)],
                                                  width: Self.cases.count, outputCount: 2 * Self.cases.count)
        var wrongTotals: [String] = [], wrongSpreads: [String] = []
        for (index, item) in Self.cases.enumerated() {
            let sums = written[2 * index], means = written[2 * index + 1]
            let values = [sums.x, sums.y, sums.z, means.x, means.y]
            // All of a light's share over the hemisphere is the whole of it: none lost or made.
            if !values.allSatisfy(\.isFinite) || abs(sums.x - 1) > 0.01 {
                wrongTotals.append("\(item): \(sums.x)")
            }
            // The share's own average direction is the average of the directions drawn.
            if abs(sums.y - means.x) > 0.01 || abs(sums.z - means.y) > 0.01 {
                wrongSpreads.append("\(item): share (\(sums.y), \(sums.z)) against drawn (\(means.x), \(means.y))")
            }
        }
        #expect(wrongTotals.isEmpty, "a light's share doesn't add up to 1: \(wrongTotals)")
        #expect(wrongSpreads.isEmpty, "the share and the directions drawn differ: \(wrongSpreads)")
    }
}
