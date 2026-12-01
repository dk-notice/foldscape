import Testing
import simd
@testable import Foldscape

/// Frame Shape and Get Out on the GPU (Renderer+CameraProbes, step 22b), on the plain box of
/// half-side 1 (0 iterations), whose corners say exactly where the shape is.
@MainActor
struct CameraProbeTests {
    static let renderer = ReferenceImageTests.renderer
    static let corners: [SIMD3<Double>] = {
        var corners: [SIMD3<Double>] = []
        for x in [-1.0, 1.0] { for y in [-1.0, 1.0] { for z in [-1.0, 1.0] { corners.append([x, y, z]) } } }
        return corners
    }()

    static func scene(_ camera: OrbitCamera) -> SceneModel {
        SceneModel(camera: camera, fractal: FurnaceTests.box)
    }

    /// From far away, from close by, from off to the side: the framed camera looks the same way,
    /// orbits the box's middle, and the box reaches the 8 % margin on one side. Within a pixel or
    /// two of the probe picture: rays through pixel centres can miss a corner by up to a pixel
    /// (the picture is 160 wide, so a pixel is about 0.02 of the −1…1 range).
    @Test(arguments: [
        OrbitCamera(target: [0, 0, 0], distance: 60, yaw: 30, pitch: 20, fieldOfView: 42),
        OrbitCamera(target: [0, 0, 0], distance: 1.8, yaw: 30, pitch: 20, fieldOfView: 42),
        OrbitCamera(target: [6, -2, 1], distance: 9, yaw: -70, pitch: -15, fieldOfView: 60),
    ])
    func frameFitsTheBox(start: OrbitCamera) async throws {
        let aspect = 1.5
        let framed = try #require(await Self.renderer.frameShape(scene: Self.scene(start), aspect: aspect))
        #expect(framed.yaw == start.yaw && framed.pitch == start.pitch)
        let spots = Self.corners.map { CameraFramingTests.screen($0, framed, aspect: aspect) }
        let xs = spots.map(\.x), ys = spots.map(\.y)
        let reach = max(xs.map(abs).max()!, ys.map(abs).max()!)
        #expect(reach > 0.86 && reach < 0.96, "reach \(reach)")
        #expect(framed.target == .zero)
        // Seen at an angle the box is lopsided in the picture (its near corners loom larger), so it
        // sits off the picture's centre: up to about a sixth of the height close up with a 60° view.
        #expect(abs(xs.max()! + xs.min()!) < 0.4 && abs(ys.max()! + ys.min()!) < 0.4, "\(xs) \(ys)")
    }

    /// Looking away from the shape there is still a shape to frame: the camera turns nothing,
    /// so the box ends up in front of it.
    @Test func frameFindsTheShapeBehindTheCamera() async throws {
        let start = OrbitCamera(target: [0, 0, 20], distance: 5, yaw: 0, pitch: 0, fieldOfView: 42)
        let framed = try #require(await Self.renderer.frameShape(scene: Self.scene(start), aspect: 1))
        #expect(dot(-framed.position, framed.forward) > 0)
    }

    @Test func getOutLeavesTheBoxNearby() async throws {
        let inside = OrbitCamera(target: [0.2, 0.1, 0], distance: 0.5, yaw: 40, pitch: 10, fieldOfView: 42)
        let out = try #require(await Self.renderer.getOut(scene: Self.scene(inside)))
        let position = out.position
        #expect(max(abs(position.x), abs(position.y), abs(position.z)) > 1, "still inside at \(position)")
        #expect(length(position - inside.position) < 1.5)
        // The orbit centre stays put: the camera turns to keep looking at it.
        #expect(length(out.target - inside.target) < 1e-9)
    }

    /// Carved Cube's middle is a closed hollow: outside the solid but with no sky in sight, so the
    /// picture is black (found at distance 1.4 on screen). Get Out leaves it for a spot with sky.
    @Test func getOutLeavesAClosedHollow() async throws {
        var scene = try #require(PresetLibrary.standard.builtInPresets().first { $0.name == "Carved Cube" }).scene
        scene.camera.distance = 1.4
        #expect(await Self.renderer.insideTest(scene: scene, at: [scene.camera.position]) == [false])
        #expect(await Self.renderer.isOpen(scene: scene, from: [scene.camera.position]) == [false])
        let out = try #require(await Self.renderer.getOut(scene: scene))
        #expect(await Self.renderer.isOpen(scene: scene, from: [out.position]) == [true])
    }

    /// Zoomed right up to the target (⌘-double-click on a surface), then pushed into the box:
    /// the search still reaches the box's faces.
    @Test func getOutWithATinyTargetDistance() async throws {
        let camera = OrbitCamera(target: [0.3, 0.2, 0.1], distance: 0.001, yaw: 40, pitch: 10, fieldOfView: 42)
        let out = try #require(await Self.renderer.getOut(scene: Self.scene(camera)))
        #expect(max(abs(out.position.x), abs(out.position.y), abs(out.position.z)) > 1)
    }

    /// Megastructure's sky shows only through narrow gaps between its slabs. From in among them the
    /// camera is in open space, so Get Out has nothing to do (it used to jump ~20 units out).
    @Test(arguments: [0.3, 1.0, 3.0, 6.0])
    func getOutStaysAmongMegastructureSlabs(distance: Double) async throws {
        var scene = try #require(PresetLibrary.standard.builtInPresets().first { $0.name == "Megastructure" }).scene
        scene.camera.distance = distance
        #expect(await Self.renderer.getOut(scene: scene) == nil)
    }

    /// Inside Carved Cube's solid (red on screen): Get Out must land where the window isn't black,
    /// not beside a pinhole of sky (it did, with "any sky" as the rule), and keep the orbit centre.
    @Test func getOutFromCarvedCubeLandsInTheOpen() async throws {
        var scene = try #require(PresetLibrary.standard.builtInPresets().first { $0.name == "Carved Cube" }).scene
        scene.camera.distance = 1.45
        #expect(await Self.renderer.insideTest(scene: scene, at: [scene.camera.position]) == [true])
        let out = try #require(await Self.renderer.getOut(scene: scene))
        let sky = try #require(await Self.renderer.skyFraction(scene: scene, from: [out.position])?.first)
        #expect(sky >= Renderer.openSky)
        #expect(out.target == scene.camera.target)
    }

    @Test func getOutOutsideDoesNothing() async {
        let outside = OrbitCamera(target: [0, 0, 0], distance: 5, yaw: 40, pitch: 10, fieldOfView: 42)
        #expect(await Self.renderer.getOut(scene: Self.scene(outside)) == nil)
    }
}
