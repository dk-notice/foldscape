import Foundation
import Testing
import simd
@testable import Foldscape

struct OrbitCameraTests {
    private func isClose(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool {
        simd_distance(a, b) < 1e-9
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

    @Test func codableRoundTrip() throws {
        let camera = OrbitCamera(target: [0.1, -2, 3.5], distance: 0.001, yaw: -42, pitch: 12, fieldOfView: 30)
        let data = try JSONEncoder().encode(camera)
        #expect(try JSONDecoder().decode(OrbitCamera.self, from: data) == camera)
    }
}
