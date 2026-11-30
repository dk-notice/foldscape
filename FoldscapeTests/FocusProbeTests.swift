import Testing
@testable import Foldscape

/// Double-click to focus measures the surface under the click (Renderer+FocusProbe).
/// With 0 iterations the shape is a plain box of half-side `shape.size`, so the answer is known:
/// a camera on the +z axis at distance 5 sees the face z = 1 exactly 4 ahead, wherever on
/// the face the click lands (the focus plane is measured along the camera's forward axis).
@MainActor
struct FocusProbeTests {
    static let renderer = ReferenceImageTests.renderer
    static let box = SceneModel(camera: OrbitCamera(target: [0, 0, 0], distance: 5, yaw: 0, pitch: 0, fieldOfView: 42),
                                fractal: Fractal(iterations: 0))
    static let size = SIMD2(400, 300)

    static func measure(_ scene: SceneModel, x: Double, y: Double) async -> Double? {
        await withCheckedContinuation { continuation in
            renderer.measureFocusDistance(scene: scene, imageX: x, y: y, pixelSize: size) {
                continuation.resume(returning: $0)
            }
        }
    }

    @Test(arguments: [(0.5, 0.5), (0.45, 0.4), (0.56, 0.58)])
    func findsTheBoxFace(x: Double, y: Double) async throws {
        let distance = try #require(await Self.measure(Self.box, x: x, y: y))
        // Within a few pixel widths: the march stops within one pixel's width of the surface.
        let pixelWidth = 2 * tan(42 * Double.pi / 360) / Double(Self.size.y) * 4
        #expect(abs(distance - 4) < 3 * pixelWidth, "measured \(distance)")
    }

    @Test func skyGivesNothing() async {
        #expect(await Self.measure(Self.box, x: 0.02, y: 0.02) == nil)
    }

    /// The lens doesn't move the probe: it always measures along the pinhole ray.
    @Test func lensDoesNotMatter() async {
        var wide = Self.box
        wide.lens = Lens(aperture: 0.3, focus: 0.2)
        #expect(await Self.measure(wide, x: 0.5, y: 0.5) == (await Self.measure(Self.box, x: 0.5, y: 0.5)))
    }
}
