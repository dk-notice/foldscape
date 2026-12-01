import Metal
import simd

/// The measurements behind View → Frame Shape and View → Get Out (step 22b). Like the surface
/// probe (`Renderer+SurfaceProbe`) they run the main kernel's `.focusProbe` mode, which returns
/// each pixel's distance along its ray to the surface (or −1 for the sky, −2 when the ray starts
/// inside the shape), so they march exactly like the picture. Where the camera goes is decided
/// by the model's maths (`OrbitCamera+Framing`); these only find out what is where.
extension Renderer {
    /// What a probe picture saw: the surface points it hit, whether any hit lies on the picture's
    /// border (so the shape may go on past it), and whether the camera was inside the shape.
    struct ProbePicture {
        var hits: [SIMD3<Double>] = []
        var touchesEdge = false
        var startedInside = false
    }

    /// Probes `width` × `height` pixels through `camera`'s pinhole, one ray through each pixel's centre.
    func probePicture(scene: SceneModel, camera: OrbitCamera, width: Int, height: Int) async -> ProbePicture {
        let aspect = Double(width) / Double(height)
        var uniforms = CameraUniforms(camera, lens: scene.lens, aspect: aspect)
        uniforms.lensRadius = 0
        guard let distances = await probe(scene: scene, cameras: [uniforms], width: width, height: height) else {
            return ProbePicture()
        }
        var picture = ProbePicture()
        let origin = camera.position
        for row in 0..<height {
            for column in 0..<width {
                let alongRay = Double(distances[row * width + column])
                if alongRay == -2 { picture.startedInside = true }
                guard alongRay > 0 else { continue }
                let x = (Double(column) + 0.5) / Double(width), y = (Double(row) + 0.5) / Double(height)
                picture.hits.append(origin + alongRay * camera.rayDirection(throughImageX: x, y: y, aspect: aspect))
                if row == 0 || column == 0 || row == height - 1 || column == width - 1 { picture.touchesEdge = true }
            }
        }
        return picture
    }

    /// The camera looking the same way with the whole visible shape filling a window `aspect` wide,
    /// or nil when nothing of the shape can be seen.
    ///
    /// First a coarse wide picture from far back on the line through the world's centre (where
    /// the shape is), backing off further while the shape runs off its edges or the probe camera
    /// is inside it; then one sharper picture from the camera that fits those points, which
    /// adds the detail the coarse one missed. Both pictures' points are fitted together.
    func frameShape(scene: SceneModel, aspect: Double) async -> OrbitCamera? {
        var wide = scene.camera
        wide.target = .zero
        wide.fieldOfView = 60
        wide.distance = 8
        var coarse = ProbePicture()
        for _ in 0..<6 {
            coarse = await probePicture(scene: scene, camera: wide, width: 96, height: 96)
            if !coarse.touchesEdge && !coarse.startedInside { break }
            wide.distance *= 3
        }
        guard let first = scene.camera.framing(coarse.hits, aspect: aspect) else { return nil }
        let width = 160, height = max(Int((Double(width) / aspect).rounded()), 1)
        let sharp = await probePicture(scene: scene, camera: first, width: width, height: height)
        return scene.camera.framing(coarse.hits + sharp.hits, aspect: aspect)
    }

    /// The camera slid without turning to the nearest open space, or nil when the camera isn't
    /// inside the shape (nothing to do) or no open spot was found.
    func getOut(scene: SceneModel) async -> OrbitCamera? {
        let camera = scene.camera
        let shells = camera.escapeCandidates()
        let spots = [camera.position] + shells.flatMap { $0 }
        guard let inside = await insideTest(scene: scene, at: spots, looking: camera.forward),
              inside[0] else { return nil }
        var rest = inside.dropFirst()
        let layout = shells.map { shell in
            defer { rest = rest.dropFirst(shell.count) }
            return Array(rest.prefix(shell.count))
        }
        guard let spot = OrbitCamera.escapeSpot(shells, inside: layout) else { return nil }
        return camera.moved(by: spot - camera.position)
    }

    /// For each spot, whether it is inside the shape: a one-pixel probe from there, which starts
    /// inside exactly when the distance estimate at the spot is negative. One pixel per spot of a
    /// single row, all in one GPU job.
    func insideTest(scene: SceneModel, at spots: [SIMD3<Double>], looking direction: SIMD3<Double>) async -> [Bool]? {
        let forward = simd_float3(normalize(direction))
        let side = abs(forward.y) < 0.99 ? simd_float3(0, 1, 0) : simd_float3(1, 0, 0)
        let right = normalize(cross(forward, side))
        let cameras = spots.map { spot in
            CameraUniforms(position: simd_float3(spot), forward: forward, right: right, up: cross(right, forward),
                           tanHalfFieldOfView: 1e-6, targetDistance: 1, aspect: 1, near: 1e-3,
                           lensRadius: 0, focusDistance: 0)
        }
        return await probe(scene: scene, cameras: cameras, width: spots.count, height: 1)?.map { $0 == -2 }
    }

    /// Runs the `.focusProbe` mode into a `width` × `height` picture and returns each pixel's
    /// value, row by row. With one camera it covers the whole picture; with several, camera `i`
    /// draws pixel `i` of a single row. Nil if the GPU can't take the job.
    private func probe(scene: SceneModel, cameras: [CameraUniforms], width: Int, height: Int) async -> [Float]? {
        let accumulation = makeAccumulation(width: width, height: height, storageMode: .shared)
        guard let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }
        if cameras.count == 1 {
            encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene,
                         debugView: .focusProbe, camera: cameras[0])
        } else {
            for (i, camera) in cameras.enumerated() {
                encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene,
                             debugView: .focusProbe, camera: camera, tile: MTLRegionMake2D(i, 0, 1, 1))
            }
        }
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            commandBuffer.addCompletedHandler { _ in done.resume() }
            commandBuffer.commit()
        }
        var pixels = [SIMD4<Float>](repeating: .zero, count: width * height)
        accumulation.getBytes(&pixels, bytesPerRow: width * MemoryLayout<SIMD4<Float>>.stride,
                              from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return pixels.map(\.x)
    }
}
