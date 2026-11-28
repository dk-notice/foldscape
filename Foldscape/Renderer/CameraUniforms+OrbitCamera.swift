import simd

extension CameraUniforms {
    /// The GPU's float copy of the camera and its lens. The model stays in Double; precision
    /// is only given up here, at the last moment, once per frame.
    init(_ camera: OrbitCamera, lens: Lens, aspect: Double) {
        self.init(
            position: simd_float3(camera.position),
            forward: simd_float3(camera.forward),
            right: simd_float3(camera.right),
            up: simd_float3(camera.up),
            tanHalfFieldOfView: Float(tan(camera.fieldOfView * .pi / 360)),
            targetDistance: Float(camera.distance),
            aspect: Float(aspect),
            near: Float(camera.nearPlane),
            lensRadius: Float(lens.lensRadius(cameraDistance: camera.distance)),
            focusDistance: Float(lens.focusDistance(cameraDistance: camera.distance))
        )
    }
}

/// The camera as the two matrices the MetalFX denoiser wants. They must describe exactly the
/// projection the shaders use (`generateRay` in Render.metal, `imagePosition` and
/// `reversedDepth` in Guides.h). Built in Double, converted at the end.
extension OrbitCamera {
    /// The near plane of the depth guide image: a thousandth of the distance to the target,
    /// so it moves in with the camera and anything near the target has plenty of depth precision.
    var nearPlane: Double { distance * 1e-3 }

    /// World → the camera's own frame: x right, y up, looking down −z (right-handed, as Metal's
    /// and most graphics conventions are).
    var worldToViewMatrix: simd_float4x4 {
        let r = right, u = up, b = -forward  // b: backwards, the view's +z
        let p = position
        let matrix = simd_double4x4(rows: [
            SIMD4(r.x, r.y, r.z, -dot(r, p)),
            SIMD4(u.x, u.y, u.z, -dot(u, p)),
            SIMD4(b.x, b.y, b.z, -dot(b, p)),
            SIMD4(0, 0, 0, 1),
        ])
        return Self.float(matrix)
    }

    /// The camera's frame → clip space, with reversed depth and no far plane: depth = near ÷
    /// distance ahead, 1 at the near plane and 0 at infinity, as `reversedDepth` writes it.
    func viewToClipMatrix(aspect: Double) -> simd_float4x4 {
        let f = 1 / tan(fieldOfView * .pi / 360)
        let matrix = simd_double4x4(rows: [
            SIMD4(f / aspect, 0, 0, 0),
            SIMD4(0, f, 0, 0),
            SIMD4(0, 0, 0, nearPlane),
            SIMD4(0, 0, -1, 0),
        ])
        return Self.float(matrix)
    }

    private static func float(_ m: simd_double4x4) -> simd_float4x4 {
        simd_float4x4(columns: (SIMD4<Float>(m.columns.0), SIMD4<Float>(m.columns.1),
                                SIMD4<Float>(m.columns.2), SIMD4<Float>(m.columns.3)))
    }
}
