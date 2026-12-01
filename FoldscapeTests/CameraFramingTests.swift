import Testing
import simd
@testable import Foldscape

/// The maths of Frame Shape and Get Out (OrbitCamera+Framing, step 22b).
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

    @Test(arguments: [1.0, 1.6, 0.6])
    func framingFitsCentresAndKeepsTheDirection(aspect: Double) throws {
        let framed = try #require(Self.camera.framing(Self.points, aspect: aspect, margin: 0.1))
        #expect(framed.yaw == Self.camera.yaw && framed.pitch == Self.camera.pitch)
        #expect(framed.fieldOfView == Self.camera.fieldOfView)
        let spots = Self.points.map { Self.screen($0, framed, aspect: aspect) }
        let xs = spots.map(\.x), ys = spots.map(\.y)
        // Inside the margin, centred on both axes, and touching the margin on at least one.
        #expect(xs.allSatisfy { abs($0) <= 0.9 + 1e-9 } && ys.allSatisfy { abs($0) <= 0.9 + 1e-9 })
        #expect(abs(xs.max()! + xs.min()!) < 1e-9)
        #expect(abs(ys.max()! + ys.min()!) < 1e-9)
        #expect(abs(max(xs.max()!, ys.max()!) - 0.9) < 1e-9)
    }

    /// Framing again changes nothing, and so does starting from somewhere else along the same direction.
    @Test func framingIsSettled() throws {
        let framed = try #require(Self.camera.framing(Self.points, aspect: 1.5))
        let again = try #require(framed.framing(Self.points, aspect: 1.5))
        #expect(length(again.position - framed.position) < 1e-9)
        var far = Self.camera
        far.distance = 300
        far.target = [-40, 10, 5]
        let fromFar = try #require(far.framing(Self.points, aspect: 1.5))
        #expect(length(fromFar.position - framed.position) < 1e-9)
    }

    @Test func framingNothingIsNil() {
        #expect(Self.camera.framing([], aspect: 1) == nil)
    }

    /// The target sits in the middle of the points' depth, on the view's centre line.
    @Test func framedTargetIsMidDepth() throws {
        let framed = try #require(Self.camera.framing(Self.points, aspect: 1))
        let depths = Self.points.map { dot($0 - framed.position, framed.forward) }
        #expect(abs(framed.distance - (depths.min()! + depths.max()!) / 2) < 1e-9)
    }

    @Test func escapeCandidatesGrowAndLookBackFirst() {
        let shells = Self.camera.escapeCandidates()
        #expect(shells.count == 24 && shells.allSatisfy { $0.count == 26 })
        let radii = shells.map { length($0[0] - Self.camera.position) }
        let fromCentre = length(Self.camera.position)
        #expect(abs(radii[0] - 0.002 * fromCentre) < 1e-9)
        #expect(zip(radii, radii.dropFirst()).allSatisfy { $1 > $0 })
        #expect(radii.last! > 20 * fromCentre)
        // The distance to the target doesn't matter: a camera that has zoomed right up to a surface
        // searches as far.
        var close = Self.camera
        close.target = close.position + 1e-4 * close.forward
        close.distance = 1e-4
        #expect(abs(length(close.escapeCandidates()[0][0] - close.position) - radii[0]) < 1e-9)
        let firstWay = normalize(shells[0][0] - Self.camera.position)
        #expect(dot(firstWay, -Self.camera.forward) > 0.8)
    }

    @Test func escapeSpotPicksTheNearestOpening() {
        let candidates = Self.camera.escapeCandidates(shells: 4)
        let closed = candidates.map { $0.map { _ in false } }
        var inside = candidates.map { $0.map { _ in true } }
        var open = closed
        #expect(OrbitCamera.escapeSpot(candidates, inside: inside, open: open) == nil)
        // Open in shell 2, direction 5, and shell 3 outside everywhere: one shell further, same way.
        open[2][5] = true
        inside[2][5] = false
        inside[3] = inside[3].map { _ in false }
        #expect(OrbitCamera.escapeSpot(candidates, inside: inside, open: open) == candidates[3][5])
        // Only the shells measured so far count.
        #expect(OrbitCamera.escapeSpot(candidates, inside: inside, open: Array(open.prefix(2))) == nil)
        // The last shell has no next one to step out to.
        open = closed
        open[3][0] = true
        #expect(OrbitCamera.escapeSpot(candidates, inside: inside, open: open) == candidates[3][0])
        // A spot whose next shell is inside stays where it is.
        open[1][7] = true
        #expect(OrbitCamera.escapeSpot(candidates, inside: inside, open: open) == candidates[1][7])
    }

    @Test func movedKeepsTheView() {
        let moved = Self.camera.moved(by: [1, 2, 3])
        #expect(length(moved.position - Self.camera.position - [1, 2, 3]) < 1e-9)
        #expect(moved.forward == Self.camera.forward && moved.distance == Self.camera.distance)
    }
}
