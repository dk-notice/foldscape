import Foundation
import simd

/// A directional light seen from the camera (steps 21b, 23b): its place on the light ball, a drag
/// that swings it, and its name in plain words. The sun uses these through `Lighting.sun`.
/// A headlight has no direction: it travels with the camera and shines where it looks.
nonisolated extension Light {
    /// The way to the light in the camera's own terms, a unit vector: x towards the picture's
    /// right, y up the picture, z towards the viewer (positive: it lights the side we see;
    /// negative: it shines from behind the scene). Includes the camera's tilt, so it matches the
    /// picture, whatever `followsCamera` says. A headlight is straight on, (0, 0, 1).
    func inView(of camera: OrbitCamera) -> SIMD3<Double> {
        guard hasDirection else { return [0, 0, 1] }
        // A travelling light's angles are already the camera's (step 78-1).
        if placement == .travels { return SIMD3(azimuth: azimuth, elevation: elevation) }
        let toLight = direction(cameraYaw: camera.yaw)
        return [(toLight * camera.right).sum(), (toLight * camera.up).sum(), -(toLight * camera.forward).sum()]
    }

    /// Points the light along `inView` (the camera's terms, as `inView(of:)`), stored as world
    /// angles or camera-turn angles as `followsCamera` says. Straight up or down keeps the
    /// azimuth, which means nothing there.
    mutating func setInView(_ inView: SIMD3<Double>, of camera: OrbitCamera) {
        if placement == .travels {
            let unit = normalize(inView)
            elevation = unit.elevation.clamped(to: Lighting.sunElevationRange)
            guard unit.x * unit.x + unit.z * unit.z > 1e-12 else { return }
            azimuth = remainder(unit.azimuth, 360)
            return
        }
        let world = normalize(Self.world(inView: inView, of: camera))
        elevation = world.elevation.clamped(to: Lighting.sunElevationRange)
        guard world.x * world.x + world.z * world.z > 1e-12 else { return }
        azimuth = remainder(followsCamera ? world.azimuth - camera.yaw : world.azimuth, 360)
    }

    /// Whether the light shines from behind the scene, towards the camera.
    func isBehindScene(seenFrom camera: OrbitCamera) -> Bool { inView(of: camera).z < 0 }

    /// Swings the light in camera view space (matching `LightBall`) so dragging right always moves
    /// the light right on screen and dragging up always raises it in view, even at steep camera
    /// pitch. Behind the scene right and left swap, as on the far side of a globe; the caller
    /// decides `fromBehind` once per drag so the light never stalls at the rim.
    mutating func swing(right degreesRight: Double, up degreesUp: Double, fromBehind: Bool,
                        inViewOf camera: OrbitCamera) {
        guard hasDirection else { return }
        let v = inView(of: camera)
        let currentEl = asin(v.y.clamped(to: -1...1)) * 180 / .pi
        let horizontal = hypot(v.x, v.z)
        let currentAz = horizontal > 1e-9
            ? atan2(v.x, v.z) * 180 / .pi
            : (fromBehind ? 180 : 0)
        let newAz = remainder(currentAz + (fromBehind ? -degreesRight : degreesRight), 360)
        let newEl = (currentEl + degreesUp).clamped(to: Lighting.sunElevationRange)
        let azRad = newAz * .pi / 180
        let elRad = newEl * .pi / 180
        let cosEl = cos(elRad)
        setInView(SIMD3(cosEl * sin(azRad), sin(elRad), cosEl * cos(azRad)), of: camera)
    }

    /// Where the light shines from, in plain words, as the camera sees it: "Upper left, in
    /// front", "Straight on", "Directly behind" (after gpucaster-mac's `DescribeLightDirection`).
    func placeName(seenFrom camera: OrbitCamera) -> String {
        guard hasDirection else { return distanceAhead > 0 ? "Ahead of the camera" : "At the camera" }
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
