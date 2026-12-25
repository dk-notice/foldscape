import Testing
import simd
@testable import Foldscape

/// The maths of Frame Shape and Get Out (OrbitCamera+Framing, step 22b).
@Suite(.tags(.model))
struct CameraFramingTests {
    static let camera = OrbitCamera(target: [3, -1, 2], distance: 7, yaw: 35, pitch: 20, fieldOfView: 42)
    /// The corners of a box away from the origin: a stand-in for the surface points seen.
    static let points: [SIMD3<Double>] = {
        var corners: [SIMD3<Double>] = []
        for x in [-1.5, 0.5] { for y in [0.2, 1.0] { for z in [-0.4, 2.0] { corners.append([x, y, z]) } } }
        return corners
    }()

    /// Where a point lands in the picture: x, y from −1 to 1 across it (y up).
    static func screen(_ p: SIMD3<Double>, _ camera: OrbitCamera, aspect: Double) -> SIMD2<Double> {
        let d = p - camera.position
        let depth = dot(d, camera.forward)
        let h = camera.tanHalfFieldOfView
        return [dot(d, camera.right) / (depth * h * aspect), dot(d, camera.up) / (depth * h)]
    }

    static let centre = SIMD3<Double>(-0.5, 0.6, 0.8)

    /// Every point inside the margin and one of them on it; same direction and field of view;
    /// orbiting the given centre.
    @Test(arguments: [1.0, 1.6, 0.6])
    func framingFitsAndOrbitsTheCentre(aspect: Double) throws {
        let framed = try #require(Self.camera.framing(Self.points, around: Self.centre, aspect: aspect, margin: 0.1))
        #expect(framed.yaw == Self.camera.yaw && framed.pitch == Self.camera.pitch)
        #expect(framed.fieldOfView == Self.camera.fieldOfView)
        #expect(framed.target == Self.centre)
        let spots = Self.points.map { Self.screen($0, framed, aspect: aspect) }
        let reach = try #require(spots.map { max(abs($0.x), abs($0.y)) }.max())
        #expect(abs(reach - 0.9) < 1e-9)
    }

    /// Framing again changes nothing, and so does starting from somewhere else along the same direction.
    @Test func framingIsSettled() throws {
        let framed = try #require(Self.camera.framing(Self.points, around: Self.centre, aspect: 1.5))
        let again = try #require(framed.framing(Self.points, around: Self.centre, aspect: 1.5))
        #expect(length(again.position - framed.position) < 1e-9)
        var far = Self.camera
        far.distance = 300
        far.target = [-40, 10, 5]
        let fromFar = try #require(far.framing(Self.points, around: Self.centre, aspect: 1.5))
        #expect(length(fromFar.position - framed.position) < 1e-9)
    }

    /// A needle along the view: its near tip stays ahead of the camera, not at it.
    @Test func framingKeepsANeedleTipAhead() throws {
        let camera = OrbitCamera(target: .zero, distance: 5, yaw: 0, pitch: 0, fieldOfView: 42)
        let needle: [SIMD3<Double>] = (0...10).map { [0.01, 0, Double($0) - 5] }  // along z, the view axis
        let framed = try #require(camera.framing(needle, around: .zero, aspect: 1))
        let nearest = try #require(needle.map { dot($0 - framed.position, framed.forward) }.min())
        #expect(nearest > 0.002)
    }

    @Test func framingNothingIsNil() {
        #expect(Self.camera.framing([], around: .zero, aspect: 1) == nil)
    }

    /// Get Out from inside a shape of radius 2: same direction, orbiting the world's centre, just
    /// beyond the shape. From further out only the orbit centre changes; from there, nothing.
    @Test func backedOutOrbitsTheMiddleBeyondTheShape() throws {
        let inside = OrbitCamera(target: [0.5, -0.2, 0.3], distance: 0.4, yaw: 35, pitch: 20, fieldOfView: 42)
        let out = try #require(inside.backedOut(ofShapeReaching: 2))
        #expect(out.target == .zero && out.yaw == inside.yaw && out.pitch == inside.pitch)
        #expect(abs(out.distance - 2.2) < 1e-9)
        var far = Self.camera
        far.distance = 40
        let recentred = try #require(far.backedOut(ofShapeReaching: 2))
        #expect(abs(recentred.distance - length(far.position)) < 1e-9 && recentred.target == .zero)
        #expect(recentred.backedOut(ofShapeReaching: 2) == nil)
        #expect(out.backedOut(ofShapeReaching: 2) == nil)
    }

    /// The 26 views Get Out measures the shape from look at the centre from all round it.
    @Test func aroundTheCentreLooksFromEveryWay() {
        let ways = OrbitCamera.aroundTheCentre.map { normalize($0.position) }
        #expect(ways.count == 26)
        #expect(ways.allSatisfy { way in ways.filter { dot($0, way) > 0.999 }.count == 1 })
        #expect(ways.allSatisfy { way in ways.contains { dot($0, way) < -0.999 } })  // each has its opposite
    }

    @MainActor
    @Test func framingAndGetOutMissesShowViewportNotice() async {
        let state = AppState.forTests()
        var beeps = 0
        state.onBeep = { beeps += 1 }
        state.measureFraming = { _, _ in nil }
        state.measureGetOut = { _ in nil }

        state.frameShape()
        while state.isMeasuringCamera { await Task.yield() }
        #expect(state.viewport.notice == "No shape in view to frame")
        #expect(beeps == 1)

        state.viewport.notice = nil
        state.getOut()
        while state.isMeasuringCamera { await Task.yield() }
        #expect(state.viewport.notice == "Already outside the shape")
        #expect(beeps == 2)
    }
}
