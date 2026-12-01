import Metal
import simd

/// The measurements behind View → Frame Shape and View → Get Out (step 22b). Like the surface
/// probe (`Renderer+SurfaceProbe`) they run the main kernel's `.focusProbe` mode, which returns
/// each pixel's distance along its ray to the surface (or −1 for the sky, −2 when the ray starts
/// inside the solid), so they march exactly like the picture. Where the camera goes is decided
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
        guard let distances = await probe(scene: scene, cameras: [uniforms], width: width, height: height)?.first else {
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
        for _ in 0..<9 {  // 8 · 3⁸ ≈ 52 000: beyond the camera's reach (`OrbitCamera.targetRange`)
            coarse = await probePicture(scene: scene, camera: wide, width: 96, height: 96)
            if !coarse.touchesEdge && !coarse.startedInside { break }
            wide.distance *= 3
        }
        // Orbit about the shape's middle: every shape is centred on the world's centre (the bounding
        // ball's centre). The visible points' own middle sits in front of it (only the front shows).
        guard let first = scene.camera.framing(coarse.hits, around: .zero, aspect: aspect) else { return nil }
        let width = 160, height = max(Int((Double(width) / aspect).rounded()), 1)
        let sharp = await probePicture(scene: scene, camera: first, width: width, height: height)
        return scene.camera.framing(coarse.hits + sharp.hits, around: .zero, aspect: aspect)
    }

    /// The camera moved to the nearest open space, still looking at its orbit centre (so the shape
    /// keeps turning about the same point), or nil when it is already in open space (nothing to do)
    /// or none was found. Open space means outside the shape with some sky in sight (`openSky`):
    /// stepping out of the solid into a closed hollow, or one with a pinhole of sky, leaves the
    /// picture black.
    ///
    /// One GPU job says which spots (the camera's own and every candidate) are inside the solid;
    /// then, nearest shell first, one job per shell measures the sky seen from the spots outside it.
    func getOut(scene: SceneModel) async -> OrbitCamera? {
        let camera = scene.camera
        let shells = camera.escapeCandidates()
        guard let inside = await insideTest(scene: scene, at: [camera.position] + shells.flatMap { $0 }) else { return nil }
        if !inside[0], await isOpen(scene: scene, from: [camera.position])?.first == true { return nil }
        var rest = inside.dropFirst()
        let insideByShell = shells.map { shell in
            defer { rest = rest.dropFirst(shell.count) }
            return Array(rest.prefix(shell.count))
        }
        for (shell, spots) in shells.enumerated() {
            let outside = spots.indices.filter { !insideByShell[shell][$0] }
            guard let sky = await isOpen(scene: scene, from: outside.map { spots[$0] }) else { return nil }
            guard let direction = zip(outside, sky).first(where: { $0.1 })?.0 else { continue }
            // One shell further the same way, when that is open too, so the camera isn't left
            // touching a wall.
            var spot = spots[direction]
            if shell + 1 < shells.count, !insideByShell[shell + 1][direction] {
                let further = shells[shell + 1][direction]
                if await isOpen(scene: scene, from: [further]) == [true] { spot = further }
            }
            // Keep the orbit centre (owner, 2026-12-01), turning to it. When it was near, the turn can
            // be large, but the camera then looks at the shape's middle or the ⌘-double-clicked spot.
            var moved = camera.moved(by: spot - camera.position)
            moved.look(at: camera.target)
            return moved
        }
        return nil
    }

    /// For each spot, whether it is inside the solid: a one-pixel probe from there, which starts
    /// inside exactly when the distance estimate at the spot is negative.
    func insideTest(scene: SceneModel, at spots: [SIMD3<Double>]) async -> [Bool]? {
        let cameras = spots.map { Self.probeCamera(at: $0, looking: [0, 0, -1], tanHalfFieldOfView: 1e-6) }
        return await probe(scene: scene, cameras: cameras, width: 1, height: 1)?.map { $0[0] == -2 }
    }

    /// The share of directions with sky in sight that makes a spot open space: 2 %. Measured
    /// (owner, 2026-12-01): Megastructure among its slabs 12–22 % (open: sky shows between them);
    /// black pockets with a pinhole or two of sky 0–0.6 % (Fractal Dodecahedron at distance 0.3,
    /// Carved Cube's channels), where "any sky at all" left the camera in the dark.
    static let openSky = 0.02

    /// For each spot, the share of directions (0…1) in which the sky can be seen: a small cube of six
    /// 48 × 48 pictures, one per axis direction, 90° each (a ray about every 2°). Each ray counts a
    /// surface within its own width as a hit, so coarse pictures close gaps: at 6 × 6 the gaps between
    /// Megastructure's slabs vanished and Get Out threw the camera ~20 units out of open space.
    /// About 14 000 rays a spot, 360 000 a shell: less than a fifth of one window frame.
    func skyFraction(scene: SceneModel, from spots: [SIMD3<Double>], resolution: Int = 48) async -> [Double]? {
        guard !spots.isEmpty else { return [] }
        let axes: [SIMD3<Double>] = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]]
        let cameras = spots.flatMap { spot in axes.map { Self.probeCamera(at: spot, looking: $0, tanHalfFieldOfView: 1) } }
        guard let faces = await probe(scene: scene, cameras: cameras, width: resolution, height: resolution) else { return nil }
        let perSpot = Double(6 * resolution * resolution)
        return spots.indices.map { i in
            Double(faces[i * 6 ..< i * 6 + 6].reduce(0) { $0 + $1.filter { $0 == -1 }.count }) / perSpot
        }
    }

    /// For each spot, whether it is open space: at least `openSky` of the directions see the sky.
    func isOpen(scene: SceneModel, from spots: [SIMD3<Double>]) async -> [Bool]? {
        await skyFraction(scene: scene, from: spots)?.map { $0 >= Self.openSky }
    }

    /// A square pinhole probe camera at `spot`.
    private static func probeCamera(at spot: SIMD3<Double>, looking direction: SIMD3<Double>,
                                    tanHalfFieldOfView: Float) -> CameraUniforms {
        let forward = simd_float3(normalize(direction))
        let side = abs(forward.y) < 0.99 ? simd_float3(0, 1, 0) : simd_float3(1, 0, 0)
        let right = normalize(cross(forward, side))
        return CameraUniforms(position: simd_float3(spot), forward: forward, right: right, up: cross(right, forward),
                              tanHalfFieldOfView: tanHalfFieldOfView, targetDistance: 1, aspect: 1, near: 1e-3,
                              lensRadius: 0, focusDistance: 0)
    }

    /// Runs the `.focusProbe` mode once per camera, each into its own `width` × `height` picture,
    /// all in one GPU job, and returns each picture's values row by row. Nil if the GPU can't take it.
    private func probe(scene: SceneModel, cameras: [CameraUniforms], width: Int, height: Int) async -> [[Float]]? {
        guard let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }
        let pictures = cameras.map { camera in
            let picture = makeAccumulation(width: width, height: height, storageMode: .shared)
            encodeSample(into: picture, sampleIndex: 0, on: commandBuffer, scene: scene, debugView: .focusProbe, camera: camera)
            return picture
        }
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            commandBuffer.addCompletedHandler { _ in done.resume() }
            commandBuffer.commit()
        }
        return pictures.map { picture in
            var pixels = [SIMD4<Float>](repeating: .zero, count: width * height)
            picture.getBytes(&pixels, bytesPerRow: width * MemoryLayout<SIMD4<Float>>.stride,
                             from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
            return pixels.map(\.x)
        }
    }
}
