import simd

/// Where the finished fractal stands in the world (step 23c): its middle's position, how it is
/// turned about that middle, and its size. Separate from the fractal's own Center and
/// transforms, which change the shape itself; this moves the whole shape without changing it,
/// so it can be turned under a fixed sun and camera.
///
/// The renderer measures every point in the fractal's own space: p_fractal = Rᵀ(p − position) / size,
/// and the distance found there times size is the distance in the world (Shaders/Placement.h).
/// The default (at the origin, unturned, size 1) is exactly the picture from before 23c.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Placement: Codable, Equatable {
    /// The fractal's middle, in world units.
    var position = SIMD3<Double>(0, 0, 0)
    /// Degrees about x, y and z, applied z first, then y, then x (`Rotation`), about the middle.
    var rotation = SIMD3<Double>(0, 0, 0)
    /// 1 is the shape's own size.
    var size: Double = 1

    /// Far enough to stand the shape beside another spot or lift it onto a ground; beyond this
    /// float precision at the far side starts to show.
    static let positionRange: ClosedRange<Double> = -5...5
    static let rotationRange: ClosedRange<Double> = -180...180
    static let sizeRange: ClosedRange<Double> = 0.25...4
}

// MARK: Loading

nonisolated extension Placement {
    /// A field missing from a saved file keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Placement()
        position = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .position) ?? d.position
        rotation = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .rotation) ?? d.rotation
        size = try c.decodeIfPresent(Double.self, forKey: .size) ?? d.size
    }

    func clamped() -> Placement {
        var placement = self
        placement.position = position.clampedComponents(to: Self.positionRange)
        placement.rotation = rotation.clampedComponents(to: Self.rotationRange)
        placement.size = size.clamped(to: Self.sizeRange)
        return placement
    }
}

// MARK: Moving it with the mouse

nonisolated extension Placement {
    /// Turned about its own middle by a drag: `right` degrees about the picture's up direction
    /// (the near side follows the pointer right) and `up` degrees about its right direction (the
    /// near side follows the pointer up). The axes are the camera's, so a drag turns the shape the
    /// way it is seen, whatever its angles already are.
    func turned(right: Double, up: Double, seenFrom camera: OrbitCamera) -> Placement {
        let byRight = simd_quatd(angle: right.radians, axis: camera.up)
        let byUp = simd_quatd(angle: -up.radians, axis: camera.right)
        var turned = self
        turned.rotation = Rotation.degrees(of: byUp * byRight * Rotation.quaternion(degrees: rotation))
        return turned.clamped()
    }

    /// Slid across the picture by `right` and `up` fractions of the picture's height, measured
    /// at the depth of the fractal's middle, so the shape follows the pointer. Its depth stays.
    func slid(rightFraction: Double, upFraction: Double, seenFrom camera: OrbitCamera) -> Placement {
        // Behind or beside the camera the picture's height there means nothing: use the target's.
        let depth = max(dot(position - camera.position, camera.forward), camera.distance * 0.1)
        let height = 2 * depth * camera.tanHalfFieldOfView
        var slid = self
        slid.position += (rightFraction * camera.right + upFraction * camera.up) * height
        return slid.clamped()
    }
}
