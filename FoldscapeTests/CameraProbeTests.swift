import Testing
import simd
@testable import Foldscape

/// Frame Shape and Get Out on the GPU (Renderer+CameraProbes, step 22b), on the plain box of
/// half-side 1 (0 iterations), whose corners say exactly where the shape is.
@Suite(.tags(.gpu))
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
        let maxAbsX = try #require(xs.map(abs).max())
        let maxAbsY = try #require(ys.map(abs).max())
        let reach = max(maxAbsX, maxAbsY)
        #expect(reach > 0.86 && reach < 0.96, "reach \(reach)")
        #expect(framed.target == .zero)
        // Seen at an angle the box is lopsided in the picture (its near corners loom larger), so it
        // sits off the picture's centre: up to about a sixth of the height close up with a 60° view.
        let minX = try #require(xs.min()), maxX = try #require(xs.max())
        let minY = try #require(ys.min()), maxY = try #require(ys.max())
        #expect(abs(maxX + minX) < 0.4 && abs(maxY + minY) < 0.4, "\(xs) \(ys)")
    }

    /// Looking away from the shape there is still a shape to frame: the camera turns nothing,
    /// so the box ends up in front of it.
    @Test func frameFindsTheShapeBehindTheCamera() async throws {
        let start = OrbitCamera(target: [0, 0, 20], distance: 5, yaw: 0, pitch: 0, fieldOfView: 42)
        let framed = try #require(await Self.renderer.frameShape(scene: Self.scene(start), aspect: 1))
        #expect(dot(-framed.position, framed.forward) > 0)
    }

    /// From inside the box: the same direction, orbiting the box's middle, just beyond its corners
    /// (√3 from the middle, ×1.1 ≈ 1.91; coarse rays count a surface within their own width as a
    /// hit, so the measured reach comes out a little bigger).
    @Test func getOutBacksOutOfTheBox() async throws {
        let inside = OrbitCamera(target: [0.2, 0.1, 0], distance: 0.5, yaw: 40, pitch: 10, fieldOfView: 42)
        let out = try #require(await Self.renderer.getOut(scene: Self.scene(inside)))
        #expect(out.target == .zero && out.yaw == inside.yaw && out.pitch == inside.pitch)
        #expect(out.distance > 1.8 && out.distance < 2.1, "\(out.distance)")
    }

    /// Zoomed right up to the target (⌘-double-click on a surface), then pushed into the box.
    @Test func getOutWithATinyTargetDistance() async throws {
        let camera = OrbitCamera(target: [0.3, 0.2, 0.1], distance: 0.001, yaw: 40, pitch: 10, fieldOfView: 42)
        let out = try #require(await Self.renderer.getOut(scene: Self.scene(camera)))
        #expect(out.target == .zero && out.distance > 1.75)
    }

    /// The owner's steps (2026-12-01): scroll into Fractal Dodecahedron (which puts the orbit centre
    /// on the surface just ahead), Get Out, then drag. The drag must turn the shape about its middle
    /// without the camera entering it: from 60 orbit positions around the new orbit centre, no
    /// picture starts inside the shape. Sierpinski Octahedron: its tips reach out between the
    /// directions where it is thin.
    @Test(arguments: ["Fractal Dodecahedron", "Sierpinski Octahedron"])
    func getOutThenOrbitStaysOutside(preset: String) async throws {
        var scene = try SceneModel.builtInPreset(preset)
        scene.camera.target = [-0.523, 0.807, -1.02]
        scene.camera.distance = 0.011
        let out = try #require(await Self.renderer.getOut(scene: scene))
        #expect(out.target == .zero)
        for yaw in stride(from: 0.0, to: 360, by: 30) {
            for pitch in [-60.0, -30, 0, 30, 60] {
                var orbited = out
                orbited.orbit(yawBy: yaw, pitchBy: pitch - out.pitch)
                let picture = await Self.renderer.probePicture(scene: scene, camera: orbited, width: 16, height: 16)
                #expect(picture.startedInside == false, "inside at yaw +\(yaw), pitch \(pitch)")
            }
        }
    }

    /// The middle of the picture (the control channel's `probe-center`): the box's near face is
    /// 1 from its middle, so from 5 away, looking straight at it, the surface is 4 ahead.
    @Test func probeCenterFindsTheFaceTheSkyAndTheInside() async {
        let facing = OrbitCamera(target: [0, 0, 0], distance: 5, yaw: 0, pitch: 0, fieldOfView: 42)
        guard case .surface(let distance) = await Self.renderer.probeCenter(scene: Self.scene(facing), detailHeight: 720) else {
            Issue.record("no surface ahead of a camera facing the box")
            return
        }
        #expect(abs(distance - 4) < 0.01, "distance \(distance)")

        let past = OrbitCamera(target: [0, 5, 0], distance: 5, yaw: 0, pitch: 0, fieldOfView: 42)
        #expect(await Self.renderer.probeCenter(scene: Self.scene(past), detailHeight: 720) == .sky)

        let inside = OrbitCamera(target: [0, 0, 0], distance: 0.5, yaw: 0, pitch: 0, fieldOfView: 42)
        #expect(await Self.renderer.probeCenter(scene: Self.scene(inside), detailHeight: 720) == .inside)
    }

    @Test func getOutOutsideDoesNothing() async {
        let outside = OrbitCamera(target: [0, 0, 0], distance: 5, yaw: 40, pitch: 10, fieldOfView: 42)
        #expect(await Self.renderer.getOut(scene: Self.scene(outside)) == nil)
    }

    /// Outside the shape but orbiting some other point: Get Out stays as far out and orbits the middle.
    @Test func getOutOutsideOrbitsTheMiddleAgain() async throws {
        let outside = OrbitCamera(target: [3, 0, 0], distance: 5, yaw: 40, pitch: 10, fieldOfView: 42)
        let out = try #require(await Self.renderer.getOut(scene: Self.scene(outside)))
        #expect(out.target == .zero && abs(out.distance - length(outside.position)) < 1e-9)
    }

    // MARK: A placed shape (step 23c)

    static let placement = Placement(position: [3, 1, -2], rotation: [0, 30, 0], size: 2)

    static func placedScene(_ camera: OrbitCamera) -> SceneModel {
        var scene = scene(camera)
        scene.placement = placement
        return scene
    }

    /// Frame Shape finds the moved, turned, enlarged box and orbits its middle.
    @Test func frameFitsAPlacedBox() async throws {
        let start = OrbitCamera(target: [0, 0, 0], distance: 6, yaw: 30, pitch: 20, fieldOfView: 42)
        let aspect = 1.5
        let framed = try #require(await Self.renderer.frameShape(scene: Self.placedScene(start), aspect: aspect))
        #expect(framed.target == Self.placement.position)
        let turn = Rotation.matrix(degrees: Self.placement.rotation)
        let corners = Self.corners.map { turn * $0 * Self.placement.size + Self.placement.position }
        let spots = corners.map { CameraFramingTests.screen($0, framed, aspect: aspect) }
        let maxAbsX = try #require(spots.map { abs($0.x) }.max())
        let maxAbsY = try #require(spots.map { abs($0.y) }.max())
        let reach = max(maxAbsX, maxAbsY)
        #expect(reach > 0.86 && reach < 0.96, "reach \(reach)")
    }

    /// Get Out from inside the placed box orbits its middle, beyond its corners (2√3 · 1.1 ≈ 3.8).
    @Test func getOutBacksOutOfAPlacedBox() async throws {
        let inside = OrbitCamera(target: Self.placement.position + [0.3, 0.2, 0], distance: 0.5, yaw: 40,
                                 pitch: 10, fieldOfView: 42)
        let out = try #require(await Self.renderer.getOut(scene: Self.placedScene(inside)))
        #expect(out.target == Self.placement.position)
        #expect(out.distance > 3.6 && out.distance < 4.2, "\(out.distance)")
    }

    // MARK: Cutouts (step 54)

    /// A camera placed inside a scooped cavity or on the cut-away side of a Slice counts as
    /// outside (`isCameraInside == false`); Frame Shape and Get Out work cleanly on sliced shapes,
    /// and Frame Shape returns nil when a Slice cuts away the entire shape.
    @Test func probesAndFramingRespectCutouts() async throws {
        // Camera at (0, 0, 0.3) is strictly inside the uncut unit box.
        let innerCamera = OrbitCamera(target: [0, 0, -1], distance: 1.3, yaw: 0, pitch: 0, fieldOfView: 42)
        let uncut = Self.scene(innerCamera)
        #expect(await Self.renderer.isCameraInside(scene: uncut) == true)

        // Scooping a sphere of radius 0.6 at the origin puts (0, 0, 0.3) outside the solid.
        var scooped = uncut
        scooped.fractal.cutout = Cutout(kind: .sphere, center: .zero, radius: 0.6)
        #expect(await Self.renderer.isCameraInside(scene: scooped) == false)

        // Slicing at z <= 0 puts (0, 0, 0.3) on the cut-away side (outside the solid).
        var sliced = uncut
        sliced.fractal.cutout = Cutout(kind: .slice, azimuth: 0, elevation: 0, offset: 0)
        #expect(await Self.renderer.isCameraInside(scene: sliced) == false)

        // Frame Shape still frames the remaining half of the sliced box cleanly.
        let view = OrbitCamera(target: .zero, distance: 6, yaw: 20, pitch: 15, fieldOfView: 42)
        var slicedView = Self.scene(view)
        slicedView.fractal.cutout = Cutout(kind: .slice, azimuth: 0, elevation: 0, offset: 0)
        let framed = try #require(await Self.renderer.frameShape(scene: slicedView, aspect: 1.5))
        #expect(framed.target == .zero && framed.distance > 2.0 && framed.distance < 6.0)

        // Get Out from inside the remaining solid half still backs out past the shape.
        let insideBackHalf = OrbitCamera(target: [0, 0, -0.4], distance: 0.2, yaw: 0, pitch: 0, fieldOfView: 42)
        var insideSliced = Self.scene(insideBackHalf)
        insideSliced.fractal.cutout = Cutout(kind: .slice, azimuth: 0, elevation: 0, offset: 0)
        let backedOut = try #require(await Self.renderer.getOut(scene: insideSliced))
        #expect(backedOut.target == .zero && backedOut.distance > 1.75)

        // Slicing completely past the box leaves nothing to frame (returns nil cleanly).
        var empty = slicedView
        empty.fractal.cutout.offset = -2
        #expect(await Self.renderer.frameShape(scene: empty, aspect: 1.5) == nil)
    }
}
