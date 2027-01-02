import Testing
import simd
@testable import Foldscape

/// Double-click to focus, ⌘-double-click and scrolling find the surface under the cursor
/// (Renderer+SurfaceProbe). With 0 iterations the shape is a plain box of half-side `shape.size`,
/// so the answer is known: a camera on the +z axis at distance 5 sees the face z = 1, 4 ahead.
@Suite(.tags(.gpu))
@MainActor
struct SurfaceProbeTests {
    static let renderer = ReferenceImageTests.renderer
    static let box = SceneModel(camera: OrbitCamera(target: [0, 0, 0], distance: 5, yaw: 0, pitch: 0, fieldOfView: 42),
                                fractal: FurnaceTests.box)
    static let size = SIMD2(400, 300)

    /// The kernel first, as the window has it before a pointer can ask: without one the probe
    /// answers nothing instead of compiling (`PipelineCacheTests`).
    static func measure(_ scene: SceneModel, x: Double, y: Double) async -> SIMD3<Double>? {
        await renderer.ensurePipeline(for: scene.fractal)
        return await withCheckedContinuation { continuation in
            renderer.probeSurface(scene: scene, imageX: x, y: y, pixelSize: size) {
                continuation.resume(returning: $0)
            }
        }
    }

    /// The point lies on the face z = 1, on the ray through the clicked pixel.
    @Test(arguments: [(0.5, 0.5), (0.45, 0.4), (0.56, 0.58)])
    func findsTheBoxFace(x: Double, y: Double) async throws {
        let point = try #require(await Self.measure(Self.box, x: x, y: y))
        // Within a few pixel widths: the march stops within one pixel's width of the surface.
        let pixelWidth = 2 * tan(42 * Double.pi / 360) / Double(Self.size.y) * 4
        #expect(abs(point.z - 1) < 3 * pixelWidth, "measured \(point)")
        let camera = Self.box.camera
        let ray = camera.rayDirection(throughImageX: x, y: y, aspect: Double(Self.size.x) / Double(Self.size.y))
        #expect(length(cross(normalize(point - camera.position), ray)) < 1e-5)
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

    static func measureZoom(_ scene: SceneModel, x: Double, y: Double,
                            pixelSize: SIMD2<Int> = size) async -> SurfaceProbeResult {
        await renderer.ensurePipeline(for: scene.fractal)
        return await withCheckedContinuation { continuation in
            renderer.probeZoom(scene: scene, imageX: x, y: y, pixelSize: pixelSize) {
                continuation.resume(returning: $0)
            }
        }
    }

    /// Aiming a couple of pixels outside the box's front edge (simulating a lacy gap) still
    /// catches the adjacent face via the 5×5 neighborhood fallback, while open sky stays nil.
    @Test func neighborhoodFallbackCatchesAdjacentEdge() async throws {
        // Box front face is [-1, 1] at z = 1 (distance 4 from camera). Half-height at z = 1 is
        // 4 * tan(21°), so the right edge x = 1 sits at normalized image x ≈ 0.5 + 1 / (2 * 4 * tan(21°) * aspect).
        let aspect = Double(Self.size.x) / Double(Self.size.y)
        let halfWidthAtFace = 4 * Self.box.camera.tanHalfFieldOfView * aspect
        let rightEdgeX = 0.5 + 1.0 / (2 * halfWidthAtFace)
        // Step 2 pixels past the right edge into sky: center ray misses, 5×5 neighborhood catches it.
        let justOutsideX = rightEdgeX + 2.0 / Double(Self.size.x)
        let point = try #require(await Self.measure(Self.box, x: justOutsideX, y: 0.5))
        #expect(abs(point.z - 1) < 0.08, "expected box front face near z = 1, got \(point)")
    }

    /// Zoom probe reports forward surface clearance (`nearestAhead`) even when the pointer sits
    /// over open sky, so scroll-in slows down near a front edge.
    @Test func zoomProbeReportsForwardClearanceOverSky() async throws {
        let result = await Self.measureZoom(Self.box, x: 0.02, y: 0.02)
        #expect(result.surface == nil)
        let clearance = try #require(result.nearestAhead)
        #expect(abs(clearance - 4.0) < 0.1, "expected ~4.0 ahead to box face z = 1, got \(clearance)")
    }

    /// On a wide viewport (3:1), the forward-clearance probe scales its width to match the
    /// viewport's aspect so off-center horizontal obstacles inside the central 65% cone are caught
    /// instead of clipped to a 1:1 square cone.
    @Test func wideViewportZoomProbeCatchesOffCenterHorizontalObstacle() async throws {
        var offCenter = Self.box
        offCenter.placement = Placement(position: [2.4, 0, 0], size: 0.5)
        let result = await Self.measureZoom(offCenter, x: 0.02, y: 0.02, pixelSize: SIMD2(900, 300))
        #expect(result.surface == nil)
        let clearance = try #require(result.nearestAhead)
        #expect(clearance > 4.7 && clearance < 5.4, "expected off-center box near ~4.9–5.2 ahead, got \(clearance)")
    }

    /// At maximum pitch (89°), a ray near the top edge passes straight down along −y; the probe
    /// must still build valid camera axes and return a finite point on the box's top face (y = 1).
    @Test func verticalRayAtHighPitchReturnsFinitePoint() async throws {
        var topDown = Self.box
        topDown.camera.pitch = OrbitCamera.pitchLimit
        topDown.camera.fieldOfView = 60
        // Pick the image y whose ray points straight along (0, -1, 0): 1° above the camera's forward.
        let y = 0.5 - tan(1 * Double.pi / 180) / (2 * topDown.camera.tanHalfFieldOfView)
        let point = try #require(await Self.measure(topDown, x: 0.5, y: y))
        #expect(point.x.isFinite && point.y.isFinite && point.z.isFinite, "non-finite probe \(point)")
        #expect(abs(point.y - 1) < 0.05, "expected top face y = 1, got \(point)")
    }

    // MARK: The surface's normal (step 82)

    static func spot(_ scene: SceneModel, x: Double, y: Double) async -> SurfaceSpot? {
        await renderer.ensurePipeline(for: scene.fractal)
        return await renderer.probeSpot(scene: scene, imageX: x, y: y, pixelSize: size)
    }

    /// The spot is the point `probeSurface` finds, with the way the face there looks: the
    /// box's front face looks along +z, its top (seen from above) along +y.
    @Test func aSpotHasTheFacesNormal() async throws {
        let front = try #require(await Self.spot(Self.box, x: 0.45, y: 0.4))
        #expect(front.point == (await Self.measure(Self.box, x: 0.45, y: 0.4)))
        #expect(simd_distance(front.normal, [0, 0, 1]) < 1e-3, "front normal \(front.normal)")

        var topDown = Self.box
        topDown.camera.pitch = 60
        let top = try #require(await Self.spot(topDown, x: 0.5, y: 0.5))
        #expect(abs(top.point.y - 1) < 0.05 && simd_distance(top.normal, [0, 1, 0]) < 1e-3, "top \(top)")
    }

    /// The ground is a surface too: under the box, it looks up. The sky is no spot.
    @Test func aSpotOnTheGroundLooksUpAndTheSkyIsNone() async throws {
        var grounded = Self.box
        grounded.ground.isShown = true
        grounded.camera.pitch = 20
        let ground = try #require(await Self.spot(grounded, x: 0.05, y: 0.95))
        #expect(abs(ground.point.y - grounded.ground.height) < 0.02, "ground point \(ground.point)")
        #expect(simd_distance(ground.normal, [0, 1, 0]) < 1e-3, "ground normal \(ground.normal)")
        #expect(await Self.spot(Self.box, x: 0.02, y: 0.02) == nil)
    }
}
