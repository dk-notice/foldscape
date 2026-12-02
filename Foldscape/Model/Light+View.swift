import Foundation
import simd

/// A directional light seen from the camera (steps 21b, 23b): its place on the light ball, a drag
/// that swings it, and its name in plain words. The sun uses these through `Lighting.sun`.
/// A headlight has no direction: it sits at the camera and shines straight in.
nonisolated extension Light {
    /// The way to the light in the camera's own terms, a unit vector: x towards the picture's
    /// right, y up the picture, z towards the viewer (positive: it lights the side we see;
    /// negative: it shines from behind the scene). Includes the camera's tilt, so it matches the
    /// picture, whatever `followsCamera` says. A headlight is straight on, (0, 0, 1).
    func inView(of camera: OrbitCamera) -> SIMD3<Double> {
        guard kind == .directional else { return [0, 0, 1] }
        let toLight = direction(cameraYaw: camera.yaw)
        return [(toLight * camera.right).sum(), (toLight * camera.up).sum(), -(toLight * camera.forward).sum()]
    }

    /// Points the light along `inView` (the camera's terms, as `inView(of:)`), stored as world
    /// angles or camera-turn angles as `followsCamera` says. Straight up or down keeps the
    /// azimuth, which means nothing there.
    mutating func setInView(_ inView: SIMD3<Double>, of camera: OrbitCamera) {
        let world = normalize(inView.x * camera.right + inView.y * camera.up - inView.z * camera.forward)
        elevation = asin(world.y.clamped(to: -1...1)).degrees.clamped(to: Lighting.sunElevationRange)
        guard world.x * world.x + world.z * world.z > 1e-12 else { return }
        let worldAzimuth = atan2(world.x, world.z).degrees
        azimuth = remainder(followsCamera ? worldAzimuth - camera.yaw : worldAzimuth, 360)
    }

    /// Whether the light shines from behind the scene, towards the camera.
    func isBehindScene(seenFrom camera: OrbitCamera) -> Bool { inView(of: camera).z < 0 }

    /// Swings the light by a drag in the picture, so its spot on a ball in front of the camera
    /// moves with the hand: right moves it towards the picture's right, up raises it. Behind the
    /// scene right and left swap, as on the far side of a globe; the caller decides the side once
    /// per drag, so the light doesn't stall at the edge.
    mutating func swing(right degreesRight: Double, up degreesUp: Double, fromBehind: Bool) {
        azimuth = remainder(azimuth + (fromBehind ? -degreesRight : degreesRight), 360)
        elevation = (elevation + degreesUp).clamped(to: Lighting.sunElevationRange)
    }

    /// Where the light shines from, in plain words, as the camera sees it: "Upper left, in
    /// front", "Straight on", "Directly behind" (after gpucaster-mac's `DescribeLightDirection`).
    func placeName(seenFrom camera: OrbitCamera) -> String {
        guard kind == .directional else { return "At the camera" }
        return Self.placeName(inView: inView(of: camera))
    }

    /// The words for a way in the camera's terms. Left, right, upper and lower count once past
    /// about 22° (0.38); "straight" and "directly" mean within about 23° of the axis (0.92).
    static func placeName(inView v: SIMD3<Double>) -> String {
        if v.z > 0.92 { return "Straight on" }
        if v.z < -0.92 { return "Directly behind" }
        if v.y > 0.92 { return "Straight above" }
        if v.y < -0.92 { return "Straight below" }
        let vertical = v.y > 0.38 ? "upper" : v.y < -0.38 ? "lower" : ""
        let horizontal = v.x > 0.38 ? "right" : v.x < -0.38 ? "left" : ""
        let place = switch (vertical, horizontal) {
        // Off the axis by 23° or more, but by less than 22° each way: mostly in front or behind.
        case ("", ""): v.z >= 0 ? "Nearly straight on" : "Nearly behind"
        case ("", _): horizontal
        case ("upper", ""): "above"
        case ("lower", ""): "below"
        default: "\(vertical) \(horizontal)"
        }
        // Front or behind follows the ball's solid or hollow dot, unless within ~3° of side-on.
        let depth = vertical.isEmpty && horizontal.isEmpty ? ""
            : v.z > 0.05 ? ", in front" : v.z < -0.05 ? ", behind" : ""
        return place.prefix(1).uppercased() + place.dropFirst() + depth
    }
}
