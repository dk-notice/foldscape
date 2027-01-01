import Foundation
import Testing
import simd
@testable import Foldscape

@Suite(.tags(.model))
nonisolated struct OrbitCameraTests {
    /// A typed yaw goes through `clamped()` (the Camera tab, step 35): it wraps round to the
    /// same direction instead of stopping at 180, as dragging the picture does.
    @Test func aTypedYawWrapsRound() {
        var camera = OrbitCamera()
        camera.yaw = 270
        #expect(camera.clamped().yaw == -90)
        camera.yaw = -200
        #expect(camera.clamped().yaw == 160)
        #expect(isClose(camera.clamped().position, camera.position))
        for bad in [Double.nan, .infinity, -.infinity] {
            camera.yaw = bad
            #expect(camera.clamped().yaw == 0)
        }
    }

    @Test func positionAtZeroAnglesIsOnPlusZ() {
        let camera = OrbitCamera(target: [1, 2, 3], distance: 5, yaw: 0, pitch: 0)
        #expect(isClose(camera.position, [1, 2, 8]))
        #expect(isClose(camera.forward, [0, 0, -1]))
        #expect(isClose(camera.right, [1, 0, 0]))
        #expect(isClose(camera.up, [0, 1, 0]))
    }

    @Test func positionFollowsYawAndPitch() {
        let quarterTurn = OrbitCamera(distance: 2, yaw: 90, pitch: 0)
        #expect(isClose(quarterTurn.position, [2, 0, 0]))
        let above = OrbitCamera(distance: 2, yaw: 0, pitch: 30)
        #expect(isClose(above.position, [0, 1, 2 * cos(Double.pi / 6)]))
    }

    @Test func axesStayPerpendicularUnitVectors() {
        let camera = OrbitCamera(yaw: 123, pitch: -67)
        for axis in [camera.forward, camera.right, camera.up] {
            #expect(abs(length(axis) - 1) < 1e-12)
        }
        #expect(abs(dot(camera.forward, camera.right)) < 1e-12)
        #expect(abs(dot(camera.forward, camera.up)) < 1e-12)
        #expect(abs(dot(camera.right, camera.up)) < 1e-12)
    }

    @Test func pitchStopsShortOfStraightUpAndDown() {
        var camera = OrbitCamera()
        camera.orbit(yawBy: 0, pitchBy: 500)
        #expect(camera.pitch == OrbitCamera.pitchLimit)
        camera.orbit(yawBy: 0, pitchBy: -1000)
        #expect(camera.pitch == -OrbitCamera.pitchLimit)
    }

    @Test func yawWrapsAround() {
        var camera = OrbitCamera(yaw: 170)
        camera.orbit(yawBy: 20, pitchBy: 0)
        #expect(abs(camera.yaw - (-170)) < 1e-9)
    }

    @Test func dollyMultipliesAndNeverReachesTheTarget() {
        var camera = OrbitCamera(distance: 4)
        camera.dolly(by: 0.5)
        #expect(camera.distance == 2)
        for _ in 0..<1000 { camera.dolly(by: 0.5) }
        #expect(camera.distance == OrbitCamera.distanceRange.lowerBound)
    }

    @Test func fieldOfViewIsClamped() {
        var camera = OrbitCamera(fieldOfView: 45)
        camera.zoomFieldOfView(by: 100)
        #expect(camera.fieldOfView == OrbitCamera.fieldOfViewRange.upperBound)
        camera.zoomFieldOfView(by: 0.001)
        #expect(camera.fieldOfView == OrbitCamera.fieldOfViewRange.lowerBound)
    }

    /// Panning by a full screen height moves the target by exactly the visible height,
    /// and the camera keeps its angles and distance.
    @Test func panMovesTargetByVisibleHeight() {
        var camera = OrbitCamera(distance: 3, yaw: 0, pitch: 0, fieldOfView: 90)
        let before = camera
        camera.pan(rightFraction: 0, upFraction: 1)
        #expect(isClose(camera.target, [0, 6, 0]))  // 2 · 3 · tan(45°) = 6
        #expect(camera.distance == before.distance)
        #expect(isClose(camera.position - camera.target, before.position - before.target))
    }

    /// Scrolling towards the pointer (step 22a): the camera slides along its ray to the point
    /// without turning, so the point stays on the same pixel; it gets closer but never arrives.
    @Test func dollyTowardsAPointKeepsItOnItsPixel() {
        var camera = OrbitCamera(target: [0.2, 0.1, 0], distance: 4, yaw: 30, pitch: 20, fieldOfView: 42)
        let ray = camera.rayDirection(throughImageX: 0.8, y: 0.3, aspect: 1.5)
        let point = camera.position + 2.5 * ray
        let (yaw, pitch) = (camera.yaw, camera.pitch)
        for _ in 0..<200 {
            camera.dolly(by: 0.85, towards: point)
            #expect(length(cross(normalize(point - camera.position), ray)) < 1e-9)
            #expect(length(point - camera.position) > 0)
        }
        #expect(camera.yaw == yaw && camera.pitch == pitch)
        #expect(length(point - camera.position) < 1e-6)  // 2.5 · 0.85²⁰⁰, at the distance limit
    }

    /// Zooming out with the pointer off to one side backs straight away from the orbit centre,
    /// which stays put (owner, 2026-12-01: it used to fly off behind the shape, and dragging then
    /// swung the shape about an empty spot).
    @Test func dollyOutKeepsTheOrbitCentre() {
        let start = OrbitCamera(target: .zero, distance: 1.96, yaw: -126, pitch: 24, fieldOfView: 42)
        let point = start.position + 0.3 * start.rayDirection(throughImageX: 0.85, y: 0.2, aspect: 1.5)
        var camera = start
        for _ in 0..<20 { camera.dolly(by: 1.15, towards: point) }
        #expect(camera.target == .zero && camera.yaw == start.yaw && camera.pitch == start.pitch)
        #expect(abs(camera.distance - 1.96 * pow(1.15, 20)) < 1e-9)
    }

    /// With the target as the point it is the plain dolly.
    @Test func dollyTowardsTheTargetIsThePlainDolly() {
        var plain = OrbitCamera(target: [1, 2, 3], distance: 4, yaw: 10, pitch: -5)
        var towards = plain
        plain.dolly(by: 0.7)
        towards.dolly(by: 0.7, towards: towards.target)
        #expect(isClose(plain.position, towards.position) && isClose(plain.target, towards.target))
    }

    /// Scaling zoom-in by clearance to the nearest surface ahead prevents a scroll tick over a gap
    /// or far wall from punching straight through a foreground edge, while leaving normal surface
    /// zooms untouched when no closer obstacle is in front.
    @Test func surfaceAwareDollySlowsNearFrontEdge() {
        let camera = OrbitCamera(target: .zero, distance: 5.0, yaw: 0, pitch: 0)
        // Over sky/gap (`point == nil`) with a front wall 0.2 ahead: a 15 % wheel tick would travel
        // 0.75 units raw, punching 0.55 units inside; surface-aware scaling keeps travel ≈ 0.03.
        let safeSkyFactor = camera.surfaceAwareDollyFactor(0.85, towards: nil, nearestAhead: 0.2)
        var moved = camera
        moved.dolly(by: safeSkyFactor)
        let travel = simd_distance(camera.position, moved.position)
        #expect(travel < 0.05 && travel > 0.01)

        // Even a huge single swipe (`factor = 0.1`) never jumps more than half the clearance.
        let safeBigFactor = camera.surfaceAwareDollyFactor(0.1, towards: nil, nearestAhead: 0.2)
        var movedBig = camera
        movedBig.dolly(by: safeBigFactor)
        #expect(simd_distance(camera.position, movedBig.position) <= 0.1001)

        // When zooming straight toward the nearest surface itself, the factor is unchanged.
        let onFront = camera.position + 0.2 * camera.forward
        #expect(camera.surfaceAwareDollyFactor(0.85, towards: onFront, nearestAhead: 0.2) == 0.85)
    }

    /// Zooming out with recentering drifts an off-center target gently back toward the shape's
    /// middle without jerking a deep close-up off screen, and keeps an already-centered target put.
    @Test func dollyOutGentlyRecentersWithoutJerkingCloseUps() {
        let centre = SIMD3<Double>(0.2, -0.1, 0.3)
        var close = OrbitCamera(target: [1.4, 0.3, -0.1], distance: 0.02, yaw: 0, pitch: 0)
        let beforeTarget = close.target
        close.dollyOut(by: 1.1, recenteringToward: centre)
        // At distance 0.02, one 10 % zoom-out tick shifts target by at most ~0.0007 (keeps framing).
        #expect(simd_distance(beforeTarget, close.target) < 0.002)
        #expect(simd_distance(close.target, centre) < simd_distance(beforeTarget, centre))

        // Pulling all the way back out to full-shape distance brings target most of the way back to the middle.
        for _ in 0..<65 { close.dollyOut(by: 1.1, recenteringToward: centre) }
        #expect(simd_distance(close.target, centre) < 0.15)

        // Already centered: stays pinned to `centre`.
        var centered = OrbitCamera(target: centre, distance: 4, yaw: -126, pitch: 24)
        for _ in 0..<10 { centered.dollyOut(by: 1.15, recenteringToward: centre) }
        #expect(centered.target == centre)
    }

    /// ⌘-double-click (step 22a): the camera stays put and turns so the point is in the middle
    /// of the picture, and orbits around it from then on.
    @Test func lookAtKeepsThePositionAndCentresThePoint() {
        var camera = OrbitCamera(target: [0, 0, 0], distance: 5, yaw: -126, pitch: 24)
        let position = camera.position
        let point = SIMD3<Double>(0.7, -0.4, 1.1)
        camera.look(at: point)
        #expect(simd_distance(camera.position, position) < 1e-9)
        #expect(isClose(camera.target, point))
        #expect(isClose(camera.rayDirection(throughImageX: 0.5, y: 0.5, aspect: 1.6), normalize(point - position)))
    }

    @Test func codableRoundTrip() throws {
        let camera = OrbitCamera(target: [0.1, -2, 3.5], distance: 0.001, yaw: -42, pitch: 12, fieldOfView: 30)
        let data = try JSONEncoder().encode(camera)
        #expect(try JSONDecoder().decode(OrbitCamera.self, from: data) == camera)
    }
}
