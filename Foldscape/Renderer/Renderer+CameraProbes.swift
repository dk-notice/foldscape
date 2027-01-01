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
    /// border (so the shape may go on past it), whether the camera was inside the shape, and
    /// whether the GPU probe itself failed.
    struct ProbePicture {
        var hits: [SIMD3<Double>] = []
        var touchesEdge = false
        var startedInside = false
        var probeFailed = false
    }

    /// Probes `width` × `height` pixels through `camera`'s pinhole, one ray through each pixel's centre.
    /// Pass `detailHeight > 0` (such as `ThumbnailRenderer.detailHeight`) when the probe must match
    /// Retina surface tolerance instead of coarse `width × height` pixel cones.
    func probePicture(scene: SceneModel, camera: OrbitCamera, width: Int, height: Int,
                      detailHeight: Float = 0) async -> ProbePicture {
        let aspect = Double(width) / Double(height)
        var uniforms = CameraUniforms(camera, lens: scene.lens, aspect: aspect)
        uniforms.lensRadius = 0
        guard let distances = await probe(scene: scene, camera: uniforms, width: width, height: height,
                                          detailHeight: detailHeight) else {
            return ProbePicture(probeFailed: true)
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
        let aspect = Self.safeAspect(aspect)
        // Infinite tiling fills every viewport edge out to `maxMarchDistance`, so frame the central
        // tile instead of backing off to the horizon.
        var probeScene = scene
        if probeScene.fractal.warp.isTiled { probeScene.fractal.warp.repeatMode = .off }
        let middle = probeScene.placement.position
        var wide = probeScene.camera
        wide.target = middle
        wide.fieldOfView = 60
        wide.distance = 8 * probeScene.placement.size
        let coarse = await wholeShape(scene: probeScene, seenBy: wide)
        guard !Task.isCancelled,
              let first = probeScene.camera.framing(coarse.hits, around: middle, aspect: aspect) else { return nil }
        let width = 160, height = max(Int((Double(width) / aspect).rounded()), 1)
        let sharp = await probePicture(scene: probeScene, camera: first, width: width, height: height)
        guard !Task.isCancelled else { return nil }
        return probeScene.camera.framing(coarse.hits + sharp.hits, around: middle, aspect: aspect)
    }

    /// A coarse 96 × 96 probe picture through `camera` (which looks at the shape's middle), backed
    /// off ×3 at a time while the shape runs off its edges or the camera is inside the shape.
    private func wholeShape(scene: SceneModel, seenBy camera: OrbitCamera) async -> ProbePicture {
        var camera = camera
        var picture = ProbePicture()
        let maxDistance = scene.fractal.isUnbounded
            ? max(8 * scene.placement.size, scene.fractal.warp.maxMarchDistance * scene.placement.size * 0.45)
            : Double.infinity
        for _ in 0..<9 {  // 8 · 3⁸ ≈ 52 000: beyond the camera's reach (`OrbitCamera.targetRange`)
            guard !Task.isCancelled else { return ProbePicture() }
            var probeScene = scene
            if probeScene.fractal.isUnbounded {
                let needed = camera.distance / max(scene.placement.size, 1e-6) + scene.fractal.warp.maxMarchDistance
                probeScene.fractal.warp.maxMarchDistance = max(probeScene.fractal.warp.maxMarchDistance, needed)
            }
            picture = await probePicture(scene: probeScene, camera: camera, width: 96, height: 96)
            if !picture.touchesEdge && !picture.startedInside { break }
            let next = camera.distance * 3
            if next > maxDistance { break }
            camera.distance = next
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
        // On an infinite tiled scene, measure the central cell so Get Out backs out cleanly around
        // the origin instead of flying past `maxMarchDistance`; then verify we didn't land inside
        // a neighboring tile.
        var probeScene = scene
        if probeScene.fractal.warp.isTiled { probeScene.fractal.warp.repeatMode = .off }
        let middle = probeScene.placement.position
        var reach = 0.0
        for var camera in OrbitCamera.aroundTheCentre {
            guard !Task.isCancelled else { return nil }
            camera.target = middle
            camera.distance *= probeScene.placement.size
            for hit in await wholeShape(scene: probeScene, seenBy: camera).hits { reach = max(reach, length(hit - middle)) }
        }
        guard !Task.isCancelled, reach > 0 else { return nil }
        var candidate: OrbitCamera
        if let backed = scene.camera.backedOut(ofShapeReaching: reach, around: middle) {
            candidate = backed
        } else if scene.fractal.warp.isTiled, await isCameraInside(scene: scene) {
            candidate = scene.camera
        } else {
            return nil
        }
        if scene.fractal.warp.isTiled {
            var testScene = scene
            for _ in 0..<6 {
                testScene.camera = candidate
                if await !isCameraInside(scene: testScene) { break }
                candidate.distance = (candidate.distance * 1.25).clamped(to: OrbitCamera.distanceRange)
            }
        }
        return candidate == scene.camera ? nil : candidate
    }

    /// The world height of the shape's lowest point, where Show Ground and Touch Shape put the
    /// ground (step 24b); nil when no shape is seen. A narrow camera far below looks straight up and
    /// finds roughly where the bottom is; then two closer pictures under the lowest point found so
    /// far refine it. Each pass's march stops up to about half its pixel short of the surface (below
    /// it, seen from under), so the coarse answer alone would leave a gap under the shape, and on a
    /// broad or tilted bottom it can pick the wrong spot: the middle pass (30°, from 2 × size, about
    /// the whole bottom) settles where, the last (12°, from 0.25 × size) how high, to ~0.001 × size.
    func lowestPoint(scene: SceneModel) async -> Double? {
        var probeScene = scene
        if probeScene.fractal.warp.isTiled { probeScene.fractal.warp.repeatMode = .off }
        let size = probeScene.placement.size
        let baseMarch = probeScene.fractal.warp.maxMarchDistance
        func sceneForProbe(at distance: Double) -> SceneModel {
            guard probeScene.fractal.isUnbounded else { return probeScene }
            var extended = probeScene
            let needed = distance / max(size, 1e-6) + baseMarch
            extended.fractal.warp.maxMarchDistance = max(baseMarch, needed)
            return extended
        }
        var below = OrbitCamera(target: probeScene.placement.position, distance: 60 * size, yaw: 0, pitch: -89,
                                fieldOfView: 12)
        var picture = await probePicture(scene: sceneForProbe(at: below.distance), camera: below, width: 160, height: 160)
        for _ in 0..<3 where picture.touchesEdge {  // a shape wider than the view: back off
            below.distance *= 3
            picture = await probePicture(scene: sceneForProbe(at: below.distance), camera: below, width: 160, height: 160)
        }
        guard var lowest = picture.hits.min(by: { $0.y < $1.y }) else { return nil }
        for (distance, fieldOfView, pixels) in [(2.0, 30.0, 256), (0.25, 12.0, 128)] {
            below.target = lowest
            below.distance = distance * size
            below.fieldOfView = fieldOfView
            let closer = await probePicture(scene: sceneForProbe(at: below.distance), camera: below, width: pixels, height: pixels)
            // A closer pass replaces the coarser one's answer, which lies short of the surface.
            if let found = closer.hits.min(by: { $0.y < $1.y }) { lowest = found }
        }
        return lowest.y
    }

    /// True when `scene.camera.position` (or the rim of its thin lens when depth of field is active)
    /// starts inside the fractal solid, which would render `insideColour` red, or when the probe
    /// fails and cannot verify the camera is outside. Uses a 1×1 `.focusProbe` (ground off, pinhole)
    /// so it matches the marcher exactly in well under a millisecond.
    func isCameraInside(scene: SceneModel,
                        distanceProbe: ((SceneModel, CameraUniforms) async -> [Float]?)? = nil) async -> Bool {
        var uniforms = CameraUniforms(scene.camera, lens: scene.lens, aspect: 1)
        uniforms.lensRadius = 0
        guard let centerInside = await probeStartedInside(scene: scene, camera: uniforms, distanceProbe: distanceProbe) else {
            return true
        }
        if centerInside { return true }
        guard let rimInside = await isLensRimInside(scene: scene, distanceProbe: distanceProbe) else {
            return true
        }
        return rimInside
    }

    /// True when depth of field is active and any sampled point on the camera's thin-lens disc
    /// (8 rim points + 4 mid-disc diagonal points) starts inside the fractal solid, which would
    /// tint blurred pixels `insideColour` red. Returns `nil` if any probe failed.
    func isLensRimInside(scene: SceneModel,
                                 distanceProbe: ((SceneModel, CameraUniforms) async -> [Float]?)? = nil) async -> Bool? {
        var uniforms = CameraUniforms(scene.camera, lens: scene.lens, aspect: 1)
        let lensRadius = uniforms.lensRadius
        guard lensRadius > 0 else { return false }
        uniforms.lensRadius = 0
        let origin = uniforms.position
        let r = uniforms.right * lensRadius
        let u = uniforms.up * lensRadius
        let diag: Float = 0.70710678  // 1 / sqrt(2)
        let midDiag: Float = 0.35355339  // 0.5 / sqrt(2)
        let offsets: [SIMD3<Float>] = [
            r, -r, u, -u,
            (r + u) * diag, (r - u) * diag, (-r + u) * diag, (-r - u) * diag,
            (r + u) * midDiag, (r - u) * midDiag, (-r + u) * midDiag, (-r - u) * midDiag,
        ]
        let cameras = offsets.map { offset in
            var camera = uniforms
            camera.position = origin + offset
            return camera
        }
        if let distanceProbe {
            // A probe handed in (the tests') is asked point by point.
            for camera in cameras {
                guard let inside = await probeStartedInside(scene: scene, camera: camera, distanceProbe: distanceProbe) else {
                    return nil
                }
                if inside { return true }
            }
            return false
        }
        // All twelve rays in one GPU job: one at a time (until 2027-01-01) was twelve round
        // trips to the GPU for every camera found outside, and a Mutate asks for each candidate.
        guard let pictures = await probe(scene: scene, cameras: cameras, width: 1, height: 1) else { return nil }
        return pictures.contains { $0.first == -2 }
    }

    private func probeStartedInside(scene: SceneModel, camera: CameraUniforms,
                                    distanceProbe: ((SceneModel, CameraUniforms) async -> [Float]?)? = nil) async -> Bool? {
        let distances: [Float]?
        if let distanceProbe {
            distances = await distanceProbe(scene, camera)
        } else {
            distances = await probe(scene: scene, camera: camera, width: 1, height: 1)
        }
        guard let first = distances?.first else {
            return nil
        }
        return first == -2
    }

    /// What the ray through the middle of the picture meets (the control channel's
    /// `probe-center`, step 65a-2).
    enum CenterProbe: Equatable, Sendable {
        /// The surface or the ground, this far from the camera. The ray runs along the camera's
        /// forward axis, so this is also the distance a lens focused there needs.
        case surface(distance: Double)
        case sky
        /// The camera is inside the shape (the picture would be `insideColour`).
        case inside
    }

    /// Marches the one ray through the middle of the picture, as the picture does: a pinhole
    /// camera (the lens never moves the middle), the ground kept if shown, and the detail of a
    /// picture `detailHeight` pixels tall. Nil if the GPU can't take it.
    func probeCenter(scene: SceneModel, detailHeight: Int) async -> CenterProbe? {
        var camera = CameraUniforms(scene.camera, lens: scene.lens, aspect: 1)
        camera.lensRadius = 0
        guard let value = await probe(scene: scene, camera: camera, width: 1, height: 1,
                                      detailHeight: Float(max(detailHeight, 1)), shapeAlone: false)?.first else {
            return nil
        }
        // The codes are `focusProbe()`'s in `Render.metal`.
        if value == -2 { return .inside }
        return value < 0 ? .sky : .surface(distance: Double(value))
    }

    /// Runs the `.focusProbe` mode through `camera` into a `width` × `height` picture and returns
    /// its values row by row. Nil if the GPU can't take it.
    private func probe(scene: SceneModel, camera: CameraUniforms, width: Int, height: Int,
                       detailHeight: Float = 0, shapeAlone: Bool = true) async -> [Float]? {
        await probe(scene: scene, cameras: [camera], width: width, height: height,
                    detailHeight: detailHeight, shapeAlone: shapeAlone)?.first
    }

    /// The same through each of `cameras`, a picture each, all in one GPU job. Every probe goes
    /// through here, so the kernel is compiled off the main thread here: Frame Shape and Get Out
    /// turn a scene's tiling off, which can need a kernel the window never drew with.
    private func probe(scene: SceneModel, cameras: [CameraUniforms], width: Int, height: Int,
                       detailHeight: Float = 0, shapeAlone: Bool = true) async -> [[Float]]? {
        var scene = scene
        if shapeAlone { scene.ground.isShown = false }
        await ensurePipeline(for: scene.fractal)
        guard let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }
        let pictures = cameras.map { _ in makeAccumulation(width: width, height: height, storageMode: .shared) }
        for (picture, camera) in zip(pictures, cameras) {
            encodeSample(into: picture, sampleIndex: 0, on: commandBuffer, scene: scene, debugView: .focusProbe,
                         camera: camera, detailHeight: detailHeight)
        }
        guard await commandBuffer.commitAndWait().error == nil else { return nil }
        return pictures.map { picture in
            var pixels = [SIMD4<Float>](repeating: .zero, count: width * height)
            picture.getBytes(&pixels, bytesPerRow: width * MemoryLayout<SIMD4<Float>>.stride,
                             from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
            return pixels.map(\.x)
        }
    }
}
