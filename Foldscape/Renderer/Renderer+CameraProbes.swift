import Metal
import simd

/// The measurements behind View → Frame Shape and View → Get Out (step 22b). Like the surface
/// probe (`Renderer+SurfaceProbe`) they run the main kernel's `.focusProbe` mode, which returns
/// each pixel's distance along its ray to the surface (or −1 for the sky, −2 when the ray starts
/// inside the solid), so they march exactly like the picture. Where the camera goes is decided
/// by the model's maths (`OrbitCamera+Framing`); these only find out what is where. They measure
/// the shape alone: the ground (step 24b) is switched off for them.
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
        guard let distances = await probe(scene: scene, camera: uniforms, width: width, height: height) else {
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
    /// First a coarse wide picture from far back on the line through the shape's middle (the
    /// world's centre, or where Placement put it), backing off further while the shape runs off its edges or the probe camera
    /// is inside it; then one sharper picture from the camera that fits those points, which
    /// adds the detail the coarse one missed. Both pictures' points are fitted together.
    func frameShape(scene: SceneModel, aspect: Double) async -> OrbitCamera? {
        let middle = scene.placement.position
        var wide = scene.camera
        wide.target = middle
        wide.fieldOfView = 60
        wide.distance = 8 * scene.placement.size
        let coarse = await wholeShape(scene: scene, seenBy: wide)
        // Orbit about the shape's middle: every shape is centred there (the bounding ball's centre).
        // The visible points' own middle sits in front of it (only the front shows).
        guard let first = scene.camera.framing(coarse.hits, around: middle, aspect: aspect) else { return nil }
        let width = 160, height = max(Int((Double(width) / aspect).rounded()), 1)
        let sharp = await probePicture(scene: scene, camera: first, width: width, height: height)
        return scene.camera.framing(coarse.hits + sharp.hits, around: middle, aspect: aspect)
    }

    /// A coarse 96 × 96 probe picture through `camera` (which looks at the shape's middle), backed
    /// off ×3 at a time while the shape runs off its edges or the camera is inside the shape.
    private func wholeShape(scene: SceneModel, seenBy camera: OrbitCamera) async -> ProbePicture {
        var camera = camera
        var picture = ProbePicture()
        for _ in 0..<9 {  // 8 · 3⁸ ≈ 52 000: beyond the camera's reach (`OrbitCamera.targetRange`)
            guard !Task.isCancelled else { return ProbePicture() }
            picture = await probePicture(scene: scene, camera: camera, width: 96, height: 96)
            if !picture.touchesEdge && !picture.startedInside { break }
            camera.distance *= 3
        }
        return picture
    }

    /// The camera backed out of the shape: looking the same way, orbiting the shape's middle (the
    /// world's centre, or where Placement put it), just beyond the farthest reach of the shape, so dragging turns the whole
    /// shape in place and never passes through it. Nil when that is where the camera already is,
    /// or no shape is seen.
    ///
    /// Owner, 2026-12-01: the first version went to the nearest spot with some sky in sight and kept
    /// the orbit centre. In Fractal Dodecahedron that was a crevice in the porous skin, facing a wall,
    /// and after scrolling in (which puts the orbit centre on the surface) dragging swung the view
    /// about a point just in front of the camera. Backing out only along the view until the sky
    /// showed wasn't enough either: orbiting from there ran into Sierpinski Octahedron's tips.
    ///
    /// The shape's reach: the farthest surface point from its middle in coarse pictures from 26
    /// directions around it (`OrbitCamera.aroundTheCentre`, moved and sized with the placement),
    /// about 240 000 rays.
    func getOut(scene: SceneModel) async -> OrbitCamera? {
        let middle = scene.placement.position
        var reach = 0.0
        for var camera in OrbitCamera.aroundTheCentre {
            guard !Task.isCancelled else { return nil }
            camera.target = middle
            camera.distance *= scene.placement.size
            for hit in await wholeShape(scene: scene, seenBy: camera).hits { reach = max(reach, length(hit - middle)) }
        }
        guard !Task.isCancelled, reach > 0 else { return nil }
        return scene.camera.backedOut(ofShapeReaching: reach, around: middle)
    }

    /// The world height of the shape's lowest point, where Show Ground and Touch Shape put the
    /// ground (step 24b); nil when no shape is seen. A narrow camera far below looks straight up and
    /// finds roughly where the bottom is; then two closer pictures under the lowest point found so
    /// far refine it. Each pass's march stops up to about half its pixel short of the surface (below
    /// it, seen from under), so the coarse answer alone would leave a gap under the shape, and on a
    /// broad or tilted bottom it can pick the wrong spot: the middle pass (30°, from 2 × size, about
    /// the whole bottom) settles where, the last (12°, from 0.25 × size) how high, to ~0.001 × size.
    func lowestPoint(scene: SceneModel) async -> Double? {
        let size = scene.placement.size
        var below = OrbitCamera(target: scene.placement.position, distance: 60 * size, yaw: 0, pitch: -89,
                                fieldOfView: 12)
        var picture = await probePicture(scene: scene, camera: below, width: 160, height: 160)
        for _ in 0..<3 where picture.touchesEdge {  // a shape wider than the view: back off
            below.distance *= 3
            picture = await probePicture(scene: scene, camera: below, width: 160, height: 160)
        }
        guard var lowest = picture.hits.min(by: { $0.y < $1.y }) else { return nil }
        for (distance, fieldOfView, pixels) in [(2.0, 30.0, 256), (0.25, 12.0, 128)] {
            below.target = lowest
            below.distance = distance * size
            below.fieldOfView = fieldOfView
            let closer = await probePicture(scene: scene, camera: below, width: pixels, height: pixels)
            // A closer pass replaces the coarser one's answer, which lies short of the surface.
            if let found = closer.hits.min(by: { $0.y < $1.y }) { lowest = found }
        }
        return lowest.y
    }

    /// True when `scene.camera.position` (or the rim of its thin lens when depth of field is active)
    /// starts inside the fractal solid, which would render `insideColour` red. Uses a 1×1
    /// `.focusProbe` (ground off, pinhole) so it matches the marcher exactly in well under a millisecond.
    func isCameraInside(scene: SceneModel) async -> Bool {
        await ensurePipeline(for: scene.fractal)
        var uniforms = CameraUniforms(scene.camera, lens: scene.lens, aspect: 1)
        let lensRadius = uniforms.lensRadius
        uniforms.lensRadius = 0
        if await probeStartedInside(scene: scene, camera: uniforms) { return true }
        guard lensRadius > 0 else { return false }
        let origin = uniforms.position
        let offsets = [
            uniforms.right * lensRadius,
            -uniforms.right * lensRadius,
            uniforms.up * lensRadius,
            -uniforms.up * lensRadius,
        ]
        for offset in offsets {
            uniforms.position = origin + offset
            if await probeStartedInside(scene: scene, camera: uniforms) { return true }
        }
        return false
    }

    /// Returns a shape mutation of `base` guaranteed not to leave the camera inside the fractal
    /// (returning nil if cancelled):
    /// 1. Up to 8 deterministic seeds at `strength` (keeps exact camera framing).
    /// 2. If `strength != .gentle`, up to 4 `.gentle` seeds (keeps exact framing in tight views).
    /// 3. Last resort (e.g. camera already inside the solid): back the first candidate's camera out
    ///    with `getOut(scene:)` so it never renders solid red.
    func safeShapeMutation(of base: SceneModel, strength: Mutation.Strength, seed: UInt64) async -> SceneModel? {
        let primaryAttempts = 8
        let gentleFallbackAttempts = strength == .gentle ? 0 : 4

        var firstCandidate: SceneModel?
        for attempt in 0..<primaryAttempts {
            guard !Task.isCancelled else { return nil }
            let candidate = Mutation.apply(.shape, strength: strength, to: base,
                                           seed: Mutation.retrySeed(for: seed, attempt: attempt))
            if firstCandidate == nil { firstCandidate = candidate }
            if !(await isCameraInside(scene: candidate)) {
                return candidate
            }
        }
        for fallback in 0..<gentleFallbackAttempts {
            guard !Task.isCancelled else { return nil }
            let attempt = primaryAttempts + fallback
            let candidate = Mutation.apply(.shape, strength: .gentle, to: base,
                                           seed: Mutation.retrySeed(for: seed, attempt: attempt))
            if !(await isCameraInside(scene: candidate)) {
                return candidate
            }
        }
        guard !Task.isCancelled, var candidate = firstCandidate else { return nil }
        if let backedOut = await getOut(scene: candidate) {
            candidate.camera = backedOut
        }
        guard !Task.isCancelled else { return nil }
        return candidate
    }

    /// Generates `count` camera-safe shape variations around `base`, preserving camera framing
    /// whenever an outside candidate exists and returning nil if cancelled.
    func safeShapeVariations(of base: SceneModel, strength: Mutation.Strength,
                             baseSeed: UInt64, count: Int = 8) async -> [SceneModel]? {
        guard count > 0 else { return [] }
        await ensurePipeline(for: base.fractal)
        var results: [SceneModel] = []
        results.reserveCapacity(count)
        for slot in 0..<count {
            guard !Task.isCancelled else { return nil }
            let slotSeed = Mutation.variationSeed(baseSeed: baseSeed, slot: slot)
            guard let safe = await safeShapeMutation(of: base, strength: strength, seed: slotSeed) else {
                return nil
            }
            results.append(safe)
        }
        return results
    }

    private func probeStartedInside(scene: SceneModel, camera: CameraUniforms) async -> Bool {
        guard let distances = await probe(scene: scene, camera: camera, width: 1, height: 1) else {
            return false
        }
        return distances.first == -2
    }

    /// Runs the `.focusProbe` mode through `camera` into a `width` × `height` picture and returns
    /// its values row by row. Nil if the GPU can't take it.
    private func probe(scene: SceneModel, camera: CameraUniforms, width: Int, height: Int) async -> [Float]? {
        var scene = scene
        scene.ground.isShown = false  // the shape alone
        guard let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }
        let picture = makeAccumulation(width: width, height: height, storageMode: .shared)
        encodeSample(into: picture, sampleIndex: 0, on: commandBuffer, scene: scene, debugView: .focusProbe, camera: camera)
        // The completed handler runs exactly once after commit, so the continuation resumes once.
        let failed: Bool = await withCheckedContinuation { continuation in
            commandBuffer.addCompletedHandler { @Sendable buffer in
                continuation.resume(returning: buffer.status == .error)
            }
            commandBuffer.commit()
        }
        guard !failed else { return nil }
        var pixels = [SIMD4<Float>](repeating: .zero, count: width * height)
        picture.getBytes(&pixels, bytesPerRow: width * MemoryLayout<SIMD4<Float>>.stride,
                         from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return pixels.map(\.x)
    }
}
