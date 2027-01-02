import simd

/// A spot on the surface in the picture: where it is in the world and which way the surface
/// faces there (a unit vector, out of the solid). What a click with a light's picture tools
/// lands on (step 82, `Light+Spot`); the renderer measures it (`Renderer.probeSpot`).
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct SurfaceSpot: Equatable, Sendable {
    var point: SIMD3<Double>
    var normal: SIMD3<Double>

    /// The normal as a light can use it for a camera at `eye`: turned to face the camera by at
    /// least `minimumFacing` (the cosine of the angle between them). A surface in the picture
    /// faces the camera, but a measured normal on a crease or a lacy edge can point a little
    /// away, and a lamp placed along it, or a light mirrored about it, would end up behind
    /// the surface it was meant to light.
    func normal(facing eye: SIMD3<Double>, minimumFacing: Double = 0.05) -> SIMD3<Double> {
        let toEye = eye - point
        guard simd_length_squared(toEye) > 0, simd_length_squared(normal) > 0 else { return normal }
        let view = simd_normalize(toEye)
        let unit = simd_normalize(normal)
        let facing = simd_dot(unit, view)
        guard facing < minimumFacing else { return unit }
        // The part of the normal across the view, with just enough of the view added.
        let across = unit - facing * view
        let acrossLength = simd_length(across)
        guard acrossLength > 1e-9 else { return view }
        let sine = (1 - minimumFacing * minimumFacing).squareRoot()
        return simd_normalize(sine * across / acrossLength + minimumFacing * view)
    }

    /// The way a mirror at this spot sends the camera's line of sight: a light from there puts
    /// its highlight on the spot, as the camera at `eye` sees it.
    func mirrored(from eye: SIMD3<Double>) -> SIMD3<Double> {
        let toEye = eye - point
        guard simd_length_squared(toEye) > 0 else { return normal }
        let view = simd_normalize(toEye)
        let facing = normal(facing: eye)
        return simd_normalize(2 * simd_dot(view, facing) * facing - view)
    }
}
