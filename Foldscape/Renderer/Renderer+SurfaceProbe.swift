import Metal
import simd

/// Finds the surface under a point of the window: for double-click to focus (step 8), ⌘-double-click
/// to orbit there and scrolling towards the pointer (step 22a).
///
/// It reuses the main kernel and its pipelines (no extra compiling, the same marcher as the
/// picture): one pixel of the `.focusProbe` mode, through a camera turned so that pixel's ray
/// is the ray under the click. The pixel's angle is the window's, so the march stops at the
/// same level of detail the picture shows. The accumulation image is 32-bit float, so the
/// distance comes back exact.
extension Renderer {
    /// The world point of the surface at image point (`x`, `y`), each 0…1 from the top left, in a
    /// picture `pixelSize` big, seen through the scene's pinhole camera (the lens never moves it).
    /// Calls `completion` on the main actor with nil for the sky, with the camera inside the shape,
    /// or if the GPU can't take the job (always called: a scroll waits for it). Doesn't wait for the GPU.
    func probeSurface(scene: SceneModel, imageX x: Double, y: Double, pixelSize: SIMD2<Int>,
                      completion: @escaping @MainActor (SIMD3<Double>?) -> Void) {
        let camera = scene.camera
        let aspect = Double(pixelSize.x) / Double(max(pixelSize.y, 1))
        let direction = camera.rayDirection(throughImageX: x, y: y, aspect: aspect)
        // Use the camera's own up vector (with an axis fallback) so near-vertical edge rays at
        // high pitch never produce a zero cross product and NaN probe camera axes.
        let rawRight = cross(direction, camera.up)
        let right = length_squared(rawRight) > 1e-12
            ? normalize(rawRight)
            : normalize(cross(direction, abs(direction.y) < 0.9 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)))
        let probeCamera = CameraUniforms(
            position: simd_float3(camera.position),
            forward: simd_float3(direction),
            right: simd_float3(right),
            up: simd_float3(cross(right, direction)),
            // One pixel spanning the window's pixel angle: 2·tan(fov/2) ÷ height.
            tanHalfFieldOfView: Float(camera.tanHalfFieldOfView / Double(max(pixelSize.y, 1))),
            targetDistance: Float(camera.distance),
            aspect: 1,
            near: Float(camera.nearPlane),
            lensRadius: 0,
            focusDistance: 0)

        let accumulation = makeAccumulation(width: 1, height: 1, storageMode: .shared)
        guard let commandBuffer = commandQueue.makeCommandBuffer() else {
            completion(nil)
            return
        }
        encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene,
                     debugView: .focusProbe, camera: probeCamera)
        let origin = camera.position
        nonisolated(unsafe) let result = accumulation  // only read after the GPU has finished with it
        commandBuffer.addCompletedHandler { @Sendable buffer in
            guard buffer.status != .error else {
                Task { @MainActor in completion(nil) }
                return
            }
            var pixel = SIMD4<Float>()
            result.getBytes(&pixel, bytesPerRow: MemoryLayout<SIMD4<Float>>.stride,
                            from: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0)
            let alongRay = Double(pixel.x)  // negative for the sky or the camera inside
            Task { @MainActor in
                completion(alongRay > 0 && alongRay.isFinite ? origin + alongRay * direction : nil)
            }
        }
        commandBuffer.commit()
    }
}
