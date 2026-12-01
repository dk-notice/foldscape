import simd

/// A camera that circles a target point, like a turntable you can also tilt.
///
/// It stores *where it looks and from how far*, not where it is: `position` is derived
/// from the target, the two angles and the distance. That keeps the camera on its orbit
/// by construction, and clamping `pitch` short of ±90° stops the view flipping over the top.
///
/// Coordinates are right-handed with +y up. At yaw 0 and pitch 0 the camera sits on the
/// +z axis looking towards −z. Angles are in degrees so saved files read naturally.
///
/// `nonisolated` because the model is plain data: tests, file saving and the renderer
/// may all touch it off the main actor.
nonisolated struct OrbitCamera: Codable, Equatable {
    /// The point the camera looks at and orbits around. Double, per the precision rule.
    var target = SIMD3<Double>(0, 0, 0)
    // Yaw, pitch and field of view are the opening view of reference/shadertoy/kifs_preview.glsl
    // (yaw 216° in its convention, pitch 0.42 rad, focal length 2.6). The distance frames the
    // default Fractal Dodecahedron (step 17b); the reference's box was seen from 2.3.

    /// Distance from the target to the camera.
    var distance: Double = 5.6
    /// Turn around the vertical axis. Increasing it moves the camera towards +x.
    var yaw: Double = -126
    /// Tilt above (+) or below (−) the target's horizontal plane.
    var pitch: Double = 24
    /// Vertical field of view: the angle from the bottom to the top edge of the image.
    /// 42° is the shadertoy's focal length 2.6: 2·atan(1/2.6).
    var fieldOfView: Double = 42

    static let pitchLimit: Double = 89
    /// Tiny on purpose: exploring a fractal means getting very close to its surface.
    static let distanceRange: ClosedRange<Double> = 1e-6...1e4
    static let fieldOfViewRange: ClosedRange<Double> = 5...120

    // MARK: Derived geometry

    /// Unit vector from the target towards the camera (spherical coordinates).
    private var offsetDirection: SIMD3<Double> {
        let yawRadians = yaw * .pi / 180
        let pitchRadians = pitch * .pi / 180
        return SIMD3(cos(pitchRadians) * sin(yawRadians),
                     sin(pitchRadians),
                     cos(pitchRadians) * cos(yawRadians))
    }

    var position: SIMD3<Double> { target + distance * offsetDirection }

    /// The camera's own axes: where it looks, its right, and its up. They are mutually
    /// perpendicular unit vectors; the ray generator builds every pixel's ray from them.
    /// World up is always +y and pitch never reaches ±90°, so `right` is never degenerate.
    var forward: SIMD3<Double> { -offsetDirection }
    var right: SIMD3<Double> { normalize(cross(forward, SIMD3(0, 1, 0))) }
    var up: SIMD3<Double> { cross(right, forward) }

    /// The unit direction of the pinhole ray through a point of the image: `x` 0…1 left to
    /// right, `y` 0…1 top to bottom, for an image `aspect` (width ÷ height) wide. The same
    /// projection as `generateRay` in CameraRay.h (docs/math.md, "The camera").
    func rayDirection(throughImageX x: Double, y: Double, aspect: Double) -> SIMD3<Double> {
        let h = tan(fieldOfView * .pi / 360)
        return normalize(forward + (x * 2 - 1) * aspect * h * right + (1 - y * 2) * h * up)
    }

    /// Height of the visible image measured at the target's distance, in world units.
    /// Panning by this much moves the scene by exactly one screen height.
    var visibleHeightAtTarget: Double { 2 * distance * tan(fieldOfView * .pi / 360) }

    // MARK: Edits

    mutating func orbit(yawBy deltaYaw: Double, pitchBy deltaPitch: Double) {
        // Keep yaw in −180…180 so the readout and saved files stay tidy.
        yaw = remainder(yaw + deltaYaw, 360)
        pitch = (pitch + deltaPitch).clamped(to: -Self.pitchLimit...Self.pitchLimit)
    }

    /// Slides the camera and target together along the camera's right and up axes.
    /// Amounts are fractions of the screen height, so the point under the cursor stays
    /// under the cursor whatever the distance or field of view.
    mutating func pan(rightFraction: Double, upFraction: Double) {
        let scale = visibleHeightAtTarget
        target += scale * (rightFraction * right + upFraction * up)
    }

    /// Multiplies the distance: 0.5 halves it, 2 doubles it. Multiplying (rather than
    /// adding) makes each scroll tick feel the same near or far, and can never pass the target.
    mutating func dolly(by factor: Double) {
        distance = (distance * factor).clamped(to: Self.distanceRange)
    }

    /// Multiplies the field of view: below 1 zooms in, above 1 zooms out.
    mutating func zoomFieldOfView(by factor: Double) {
        fieldOfView = (fieldOfView * factor).clamped(to: Self.fieldOfViewRange)
    }
}

// MARK: Loading

nonisolated extension OrbitCamera {
    /// A field missing from a saved file keeps its default, so older files still open.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = OrbitCamera()
        target = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .target) ?? d.target
        distance = try c.decodeIfPresent(Double.self, forKey: .distance) ?? d.distance
        yaw = try c.decodeIfPresent(Double.self, forKey: .yaw) ?? d.yaw
        pitch = try c.decodeIfPresent(Double.self, forKey: .pitch) ?? d.pitch
        fieldOfView = try c.decodeIfPresent(Double.self, forKey: .fieldOfView) ?? d.fieldOfView
    }

    /// The camera with every value made safe to draw: a file or a hand edit can hold
    /// anything. Pitch ±90° would make `right` zero and every ray NaN.
    func clamped() -> OrbitCamera {
        var camera = self
        camera.target = SIMD3(target.x.clamped(to: Self.targetRange),
                              target.y.clamped(to: Self.targetRange),
                              target.z.clamped(to: Self.targetRange))
        camera.distance = distance.clamped(to: Self.distanceRange)
        camera.yaw = remainder(yaw, 360)
        camera.pitch = pitch.clamped(to: -Self.pitchLimit...Self.pitchLimit)
        camera.fieldOfView = fieldOfView.clamped(to: Self.fieldOfViewRange)
        return camera
    }

    /// Far beyond any shape (the bounding ball is a few units), short of float trouble.
    static let targetRange: ClosedRange<Double> = -1e4...1e4
}
