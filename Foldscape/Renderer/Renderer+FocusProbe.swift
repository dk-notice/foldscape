import Metal
import simd

/// Finds the surface under a point of the window, for double-click to focus.
///
/// It reuses the main kernel and its pipelines (no extra compiling, the same marcher as the
/// picture): one pixel of the `.focusProbe` mode, through a camera turned so that pixel's ray
/// is the ray under the click. The pixel's angle is the window's, so the march stops at the
/// same level of detail the picture shows. The accumulation image is 32-bit float, so the
/// distance comes back exact.
extension Renderer {
    /// How far in front of the camera (along its forward axis, as the focus plane is measured)
    /// the surface is at image point (`x`, `y`), each 0…1 from the top left, in a picture
    /// `pixelSize` big. Calls `completion` on the main actor with nil for the sky or with the
    /// camera inside the shape. Doesn't wait for the GPU.
    func measureFocusDistance(scene: SceneModel, imageX x: Double, y: Double, pixelSize: SIMD2<Int>,
                              completion: @escaping @MainActor (Double?) -> Void) {
        let camera = scene.camera
        let aspect = Double(pixelSize.x) / Double(max(pixelSize.y, 1))
        let direction = camera.rayDirection(throughImageX: x, y: y, aspect: aspect)
        let right = normalize(cross(direction, SIMD3(0, 1, 0)))
        let probeCamera = CameraUniforms(
            position: simd_float3(camera.position),
            forward: simd_float3(direction),
            right: simd_float3(right),
            up: simd_float3(cross(right, direction)),
            // One pixel spanning the window's pixel angle: 2·tan(fov/2) ÷ height.
            tanHalfFieldOfView: Float(tan(camera.fieldOfView * .pi / 360) / Double(max(pixelSize.y, 1))),
            targetDistance: Float(camera.distance),
            aspect: 1,
            near: Float(camera.nearPlane),
            lensRadius: 0,
            focusDistance: 0)

        let accumulation = makeAccumulation(width: 1, height: 1, storageMode: .shared)
        guard let commandBuffer = commandQueue.makeCommandBuffer() else { return }
        encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene,
                     debugView: .focusProbe, camera: probeCamera)
        // Along the ray → along the camera's forward axis.
        let forwardShare = dot(direction, camera.forward)
        nonisolated(unsafe) let result = accumulation  // only read after the GPU has finished with it
        commandBuffer.addCompletedHandler { @Sendable _ in
            var pixel = SIMD4<Float>()
            result.getBytes(&pixel, bytesPerRow: MemoryLayout<SIMD4<Float>>.stride,
                            from: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0)
            let alongRay = Double(pixel.x)
            Task { @MainActor in
                completion(alongRay > 0 ? alongRay * forwardShare : nil)
            }
        }
        commandBuffer.commit()
    }
}
