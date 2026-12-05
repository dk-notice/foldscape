import Foundation
import Testing
import simd
@testable import Foldscape

struct OrbitCameraTests {
    /// A typed yaw goes through `clamped()` (the Camera tab, step 35): it wraps round to the
    /// same direction instead of stopping at 180, as dragging the picture does.
    @Test func aTypedYawWrapsRound() {
        var camera = OrbitCamera()
        camera.yaw = 270
        #expect(camera.clamped().yaw == -90)
        camera.yaw = -200
        #expect(camera.clamped().yaw == 160)
        #expect(isClose(camera.clamped().position, camera.position))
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
