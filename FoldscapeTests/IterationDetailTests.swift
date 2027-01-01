import Testing
import simd
@testable import Foldscape

/// Bug fix (after step 22c): raising Iterations above 12 changed nothing, even zoomed in very close.
/// At scale 2.75 each iteration's detail is 2.75 times smaller: iteration 13's is about 2·10⁻⁶ across,
/// and the marcher counted anything within 10⁻⁶ × (1 + |p|) ≈ 2.4·10⁻⁶ of the surface as a hit,
/// so it never saw it. The floor is now 10⁻⁷ × (1 + |p|), near what float itself can resolve
/// (`surfaceTolerance` in Marcher.h, docs/features/shape.md).
///
/// The camera zooms in on the default Fractal Dodecahedron the way scrolling does in the app: probe the
/// surface under the middle of the picture, orbit that point from closer, repeat.
@Suite(.tags(.gpu))
@MainActor
struct IterationDetailTests {
    static let renderer = ReferenceImageTests.renderer
    static let size = (width: 160, height: 100)

    /// The default scene seen from `distance` away from its surface, looking straight on as the
    /// default camera does.
    static func closeUp(distance: Double) async throws -> SceneModel {
        var scene = SceneModel()
        var step = 0.1
        while true {
            for _ in 0..<2 {  // a second probe from closer lands nearer the surface
                let point = try #require(await SurfaceProbeTests.measure(scene, x: 0.5, y: 0.5))
                scene.camera.target = point
                scene.camera.distance = max(step, distance)
            }
            if step <= distance { return scene }
            step /= 10
        }
    }

    /// The share of pixels whose normal colour differs by more than 8 of 255 in some channel.
    static func changedShare(_ a: PixelImage, _ b: PixelImage) -> Double {
        let pixels = a.width * a.height
        let changed = (0..<pixels).filter { p in
            (0..<3).contains { abs(Int(a.bytes[p * 4 + $0]) - Int(b.bytes[p * 4 + $0])) > 8 }
        }.count
        return Double(changed) / Double(pixels)
    }

    static func normals(_ scene: SceneModel, iterations: Int, name: String) throws -> PixelImage {
        var scene = scene
        scene.fractal.iterations = iterations
        let image = PixelImage(texture: renderer.renderOffscreen(
            width: size.width, height: size.height, scene: scene, debugView: .normals))
        try image.writePNG(to: ReferenceImageTests.outputFolder.appending(path: "iteration-detail-\(name)-\(iterations).png"))
        return image
    }

    /// From 10⁻⁴ away (a 160-pixel picture is then about 10⁻⁶ wide), iterations 13 and 14 each
    /// add detail. Measured before the fix: 12 → 13 changed 72% of the pixels but 13 → 14 only 23%
    /// (the change of a slightly fatter surface, not new detail). After: 99.6% and 96%.
    @Test(arguments: [(12, 13), (13, 14)])
    func eachIterationAddsDetailCloseUp(fewer: Int, more: Int) async throws {
        let scene = try await Self.closeUp(distance: 1e-4)
        // The pair is in the name: both cases render 13 iterations, and a picture of one name
        // written by two cases at once is a file half one's and half the other's.
        let share = Self.changedShare(try Self.normals(scene, iterations: fewer, name: "1e-4-\(fewer)-to-\(more)"),
                                      try Self.normals(scene, iterations: more, name: "1e-4-\(fewer)-to-\(more)"))
        #expect(share > 0.6, """
            Close up, \(fewer) → \(more) iterations changed only \(Int(share * 100))% of the pixels. \
            Pictures in \(ReferenceImageTests.outputFolder.path).
            """)
    }
}
