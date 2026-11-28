import simd

extension CameraUniforms {
    /// The GPU's float copy of the camera. The model stays in Double; precision is only
    /// given up here, at the last moment, once per frame.
    init(_ camera: OrbitCamera) {
        self.init(
            position: simd_float3(camera.position),
            forward: simd_float3(camera.forward),
            right: simd_float3(camera.right),
            up: simd_float3(camera.up),
            tanHalfFieldOfView: Float(tan(camera.fieldOfView * .pi / 360)),
            targetDistance: Float(camera.distance)
        )
    }
}
