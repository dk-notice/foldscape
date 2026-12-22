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
    private func isLensRimInside(scene: SceneModel,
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
        for offset in offsets {
            uniforms.position = origin + offset
            guard let inside = await probeStartedInside(scene: scene, camera: uniforms, distanceProbe: distanceProbe) else {
                return nil
            }
            if inside { return true }
        }
        return false
    }

    /// Coarse shaded-frame brightness measured on an aspect-matched (~192-pixel, exact `16 × 12` at
    /// `4:3`), 4-sample presented render at Retina detail (`ThumbnailRenderer.detailHeight`), matching
    /// the actual sRGB pixels shown on screen.
    struct ShadedBrightness {
        /// Pixels with `max(r, g, b) >= 20` on the 0–255 sRGB scale (clearly visible above black).
        var litPixels: Int
        /// Mean Rec. 709 luma (`Y'`) computed over the encoded sRGB bytes, in 0...1.
        var meanLuma: Double
    }

    /// Sanitizes an arbitrary viewport aspect ratio into a safe finite range (`0.25...4.0`),
    /// defaulting to `4:3` for non-positive or non-finite values.
    private static func safeAspect(_ aspect: Double) -> Double {
        aspect.isFinite && aspect > 0 ? aspect.clamped(to: 0.25...4.0) : (4.0 / 3.0)
    }

    /// Probe grid dimensions (~192 pixels total, exact `16 × 12` at `4:3`) matched to `aspect` so
    /// visibility and brightness thresholds stay calibrated across wide and narrow viewports.
    static func probeGridSize(for aspect: Double) -> SIMD2<Int> {
        let safeAspect = Self.safeAspect(aspect)
        let targetArea = 192.0
        let height = max(6, Int((targetArea / safeAspect).squareRoot().rounded()))
        let width = max(6, Int((Double(height) * safeAspect).rounded()))
        return SIMD2(width, height)
    }

    /// Minimum shaded brightness required so a mutation neither extinguishes the scene to pitch
    /// black nor collapses an emissive/lit specimen into an unlit wall.
    struct BrightnessFloor {
        var minLitPixels: Int
        var minMeanLuma: Double

        static let none = BrightnessFloor(minLitPixels: 0, minMeanLuma: 0)
        static let recovery = BrightnessFloor(minLitPixels: 4, minMeanLuma: 0.01)

        var isActive: Bool { minLitPixels > 0 || minMeanLuma > 0 }

        func passes(_ brightness: ShadedBrightness) -> Bool {
            brightness.litPixels >= minLitPixels && brightness.meanLuma >= minMeanLuma
        }
    }

    /// Result of probing a candidate shape mutation from the scene's camera.
    enum ShapeCandidateState {
        case usable        // camera (and DoF lens disc) outside, fractal clearly visible and lit
        case cameraInside  // camera or DoF lens disc starts inside the solid (would render red)
        case notVisible    // fractal vanished, shifted out of frame, or rendered pitch black
    }

    /// Probes an aspect-matched `.focusProbe` grid (~192 pixels, `16 × 12` at `4:3`) at Retina
    /// surface tolerance (`ThumbnailRenderer.detailHeight`), checks the thin-lens disc when depth of
    /// field is on, and checks a fast 4-sample shaded render so shape mutations are rejected when
    /// they engulf the camera (red), thin out into nothing at Retina detail, or drop an unlit wall
    /// right in front of the lens (black).
    func probeShapeCandidate(scene: SceneModel, minHits: Int,
                             brightnessFloor: BrightnessFloor,
                             aspect: Double = 4.0 / 3.0,
                             brightnessProbe: ((SceneModel) async -> ShadedBrightness?)? = nil,
                             distanceProbe: ((SceneModel, CameraUniforms) async -> [Float]?)? = nil) async -> ShapeCandidateState {
        let grid = Self.probeGridSize(for: aspect)
        let picture = await probePicture(scene: scene, camera: scene.camera, width: grid.x, height: grid.y,
                                         detailHeight: ThumbnailRenderer.detailHeight)
        if picture.probeFailed { return .notVisible }
        if picture.startedInside { return .cameraInside }
        switch await isLensRimInside(scene: scene, distanceProbe: distanceProbe) {
        case true: return .cameraInside
        case nil: return .notVisible
        case false: break
        }
        guard picture.hits.count >= minHits else { return .notVisible }
        if brightnessFloor.isActive {
            guard let brightness = await (brightnessProbe ?? {
                await self.probeShadedBrightness(scene: $0, width: grid.x, height: grid.y)
            })(scene),
                  brightnessFloor.passes(brightness) else {
                return .notVisible
            }
        }
        return .usable
    }

    /// Measures Retina-detail hit count and presented shaded brightness on `base` once so every
    /// candidate in a mutation or 3×3 variations roll compares against the same floor.
    private func shapeProbeBaseline(for base: SceneModel, aspect: Double) async -> (minHits: Int, brightnessFloor: BrightnessFloor, baseInside: Bool) {
        let grid = Self.probeGridSize(for: aspect)
        let basePicture = await probePicture(scene: base, camera: base.camera, width: grid.x, height: grid.y,
                                             detailHeight: ThumbnailRenderer.detailHeight)
        let baseHits = basePicture.hits.count
        // Scale the hit floor to small/distant shapes (1…7 hits on the ~192-pixel grid) so valid
        // in-frame mutations aren't all rejected, while keeping 4 when `baseHits == 0`
        // (off-screen or empty base) so recovery still reframes onto a clearly visible solid.
        let minHits: Int
        if baseHits == 0 {
            minHits = 4
        } else if baseHits < 8 {
            minHits = max(1, baseHits / 2)
        } else {
            minHits = min(12, baseHits / 2)
        }
        let baseInside: Bool
        if basePicture.startedInside {
            baseInside = true
        } else {
            baseInside = (await isLensRimInside(scene: base)) == true
        }
        let floor = await brightnessFloor(for: base, baseInside: baseInside, aspect: aspect)
        return (minHits, floor, baseInside)
    }

    func brightnessFloor(for base: SceneModel, baseInside: Bool = false,
                         aspect: Double = 4.0 / 3.0) async -> BrightnessFloor {
        if baseInside { return .recovery }
        await ensurePipeline(for: base.fractal)
        let grid = Self.probeGridSize(for: aspect)
        guard let baseBrightness = await probeShadedBrightness(scene: base, width: grid.x, height: grid.y) else {
            return .recovery
        }
        // If the user's current view is already pitch black, don't block mutations from recovering it.
        guard baseBrightness.litPixels >= 4 else { return .none }
        return BrightnessFloor(
            minLitPixels: min(10, max(4, baseBrightness.litPixels / 3)),
            minMeanLuma: min(0.03, baseBrightness.meanLuma * 0.25)
        )
    }

    /// Returns a safe mutation of `base` for any scope (`Shape`, `Surface`, or `Light`), rejecting
    /// candidates that put the camera inside the solid (red) or extinguish the rendered picture to
    /// near-black. Pass `aspect` for the viewport's aspect ratio and `shownScene` to probe each
    /// candidate through an active Mixer blend while still returning the mutated End A scene.
    /// Returns nil if cancelled or if no usable candidate exists.
    func safeMutation(scope: Mutation.Scope, of base: SceneModel,
                      strength: Mutation.Strength, seed: UInt64,
                      aspect: Double = 4.0 / 3.0,
                      shownScene: (@Sendable (SceneModel) -> SceneModel)? = nil) async -> SceneModel? {
        switch scope {
        case .shape:
            return await safeShapeMutation(of: base, strength: strength, seed: seed,
                                           aspect: aspect, shownScene: shownScene)
        case .surface, .light:
            let display = shownScene ?? { $0 }
            let floor = await brightnessFloor(for: display(base), aspect: aspect)
            return await safeLookMutation(scope: scope, of: base, strength: strength,
                                          seed: seed, brightnessFloor: floor,
                                          aspect: aspect, shownScene: shownScene)
        }
    }

    /// Generates `count` safe variations around `base` for any scope (`Shape`, `Surface`, or `Light`),
    /// leaving failed slots as `nil` instead of duplicating another slot or repeating `base`.
    /// Returns `nil` only if cancelled.
    func safeVariations(scope: Mutation.Scope, of base: SceneModel, strength: Mutation.Strength,
                        baseSeed: UInt64, count: Int = 8,
                        aspect: Double = 4.0 / 3.0,
                        shownScene: (@Sendable (SceneModel) -> SceneModel)? = nil,
                        brightnessFloorOverride: BrightnessFloor? = nil) async -> [SceneModel?]? {
        guard count > 0 else { return [] }
        switch scope {
        case .shape:
            return await safeShapeVariations(of: base, strength: strength, baseSeed: baseSeed,
                                             count: count, aspect: aspect, shownScene: shownScene)
        case .surface, .light:
            let display = shownScene ?? { $0 }
            let floor: BrightnessFloor
            if let brightnessFloorOverride {
                floor = brightnessFloorOverride
            } else {
                floor = await brightnessFloor(for: display(base), aspect: aspect)
            }
            var results: [SceneModel?] = []
            results.reserveCapacity(count)
            for slot in 0..<count {
                guard !Task.isCancelled else { return nil }
                let slotSeed = Mutation.variationSeed(baseSeed: baseSeed, slot: slot)
                let safe = await safeLookMutation(scope: scope, of: base, strength: strength,
                                                  seed: slotSeed, brightnessFloor: floor,
                                                  aspect: aspect, shownScene: shownScene)
                guard !Task.isCancelled else { return nil }
                results.append(safe)
            }
            return results
        }
    }

    /// Re-rolls `.surface` or `.light` mutations if a candidate extinguishes the scene to black
    /// (e.g. swinging the sun behind a dark-sky fractal or dropping elevation below the horizon).
    func safeLookMutation(scope: Mutation.Scope, of base: SceneModel, strength: Mutation.Strength,
                          seed: UInt64, brightnessFloor: BrightnessFloor,
                          aspect: Double = 4.0 / 3.0,
                          shownScene: (@Sendable (SceneModel) -> SceneModel)? = nil,
                          brightnessProbe: ((SceneModel) async -> ShadedBrightness?)? = nil) async -> SceneModel? {
        let primary = Mutation.apply(scope, strength: strength, to: base, seed: seed)
        guard brightnessFloor.isActive else { return primary }
        let display = shownScene ?? { $0 }
        let grid = Self.probeGridSize(for: aspect)
        if brightnessProbe == nil { await ensurePipeline(for: display(base).fractal) }

        let primaryAttempts = 8
        let gentleFallbackAttempts = strength == .gentle ? 0 : 4

        func consider(_ candidate: SceneModel) async -> SceneModel? {
            let probed = display(candidate)
            guard let brightness = await (brightnessProbe ?? {
                await self.probeShadedBrightness(scene: $0, width: grid.x, height: grid.y)
            })(probed) else { return nil }
            return brightnessFloor.passes(brightness) ? candidate : nil
        }

        for attempt in 0..<primaryAttempts {
            guard !Task.isCancelled else { return nil }
            let candidate = attempt == 0
                ? primary
                : Mutation.apply(scope, strength: strength, to: base,
                                 seed: Mutation.retrySeed(for: seed, attempt: attempt))
            if let accepted = await consider(candidate) { return accepted }
        }
        for fallback in 0..<gentleFallbackAttempts {
            guard !Task.isCancelled else { return nil }
            let attempt = primaryAttempts + fallback
            let candidate = Mutation.apply(scope, strength: .gentle, to: base,
                                           seed: Mutation.retrySeed(for: seed, attempt: attempt))
            if let accepted = await consider(candidate) { return accepted }
        }
        return nil
    }

    /// Returns a shape mutation of `base` that keeps the camera outside the fractal AND keeps the
    /// fractal visible and lit in frame (returning nil if cancelled or if no visible shape could be found):
    /// 1. Up to 10 deterministic seeds at `strength` (keeps exact camera framing).
    /// 2. If `strength != .gentle`, up to 6 `.gentle` seeds (keeps exact framing in tight views).
    /// 3. Last resort: if a candidate enclosed the camera, back it out with `getOut(scene:)` (or
    ///    `frameShape` if backing out still leaves it off-screen); otherwise try `frameShape` on the
    ///    first primary and gentle candidates in case the shape shifted out of view. Every fallback
    ///    camera is verified with `probeShapeCandidate` before returning; returns nil rather than
    ///    stranding the user in a dead, empty, or red scene.
    func safeShapeMutation(of base: SceneModel, strength: Mutation.Strength, seed: UInt64,
                           aspect: Double = 4.0 / 3.0,
                           shownScene: (@Sendable (SceneModel) -> SceneModel)? = nil) async -> SceneModel? {
        let display = shownScene ?? { $0 }
        let baseline = await shapeProbeBaseline(for: display(base), aspect: aspect)
        return await safeShapeMutation(of: base, strength: strength, seed: seed,
                                       minHits: baseline.minHits, brightnessFloor: baseline.brightnessFloor,
                                       aspect: aspect, display: display)
    }

    private func safeShapeMutation(of base: SceneModel, strength: Mutation.Strength,
                                   seed: UInt64, minHits: Int,
                                   brightnessFloor: BrightnessFloor,
                                   aspect: Double,
                                   display: (SceneModel) -> SceneModel) async -> SceneModel? {
        let primaryAttempts = 10
        let gentleFallbackAttempts = strength == .gentle ? 0 : 6

        var firstCandidate: SceneModel?
        var firstGentleCandidate: SceneModel?
        var firstInsideCandidate: SceneModel?
        for attempt in 0..<primaryAttempts {
            guard !Task.isCancelled else { return nil }
            let candidate = Mutation.apply(.shape, strength: strength, to: base,
                                           seed: Mutation.retrySeed(for: seed, attempt: attempt))
            if firstCandidate == nil { firstCandidate = candidate }
            switch await probeShapeCandidate(scene: display(candidate), minHits: minHits,
                                             brightnessFloor: brightnessFloor, aspect: aspect) {
            case .usable:
                return candidate
            case .cameraInside:
                if firstInsideCandidate == nil { firstInsideCandidate = candidate }
            case .notVisible:
                break
            }
        }
        for fallback in 0..<gentleFallbackAttempts {
            guard !Task.isCancelled else { return nil }
            let attempt = primaryAttempts + fallback
            let candidate = Mutation.apply(.shape, strength: .gentle, to: base,
                                           seed: Mutation.retrySeed(for: seed, attempt: attempt))
            if firstGentleCandidate == nil { firstGentleCandidate = candidate }
            switch await probeShapeCandidate(scene: display(candidate), minHits: minHits,
                                             brightnessFloor: brightnessFloor, aspect: aspect) {
            case .usable:
                return candidate
            case .cameraInside:
                if firstInsideCandidate == nil { firstInsideCandidate = candidate }
            case .notVisible:
                break
            }
        }
        guard !Task.isCancelled else { return nil }
        if var inside = firstInsideCandidate {
            if let backedOut = await getOut(scene: display(inside)) {
                inside.camera = backedOut
                guard !Task.isCancelled else { return nil }
                if await probeShapeCandidate(scene: display(inside), minHits: 4,
                                             brightnessFloor: brightnessFloor, aspect: aspect) == .usable {
                    return inside
                }
            }
            if let framed = await framedFallback(for: inside, brightnessFloor: brightnessFloor,
                                                 aspect: aspect, display: display) { return framed }
        }
        // Try reframing unique remaining fallback candidates (primary, then gentle) in case the
        // first candidate vanished while a gentler one is a solid shifted off-screen.
        var tried: [SceneModel] = firstInsideCandidate.map { [$0] } ?? []
        for candidate in [firstCandidate, firstGentleCandidate].compactMap(\.self) {
            guard !Task.isCancelled else { return nil }
            if tried.contains(candidate) { continue }
            tried.append(candidate)
            if let framed = await framedFallback(for: candidate, brightnessFloor: brightnessFloor,
                                                 aspect: aspect, display: display) { return framed }
        }
        return nil
    }

    private func framedFallback(for candidate: SceneModel, brightnessFloor: BrightnessFloor,
                                aspect: Double,
                                display: (SceneModel) -> SceneModel) async -> SceneModel? {
        guard !Task.isCancelled, let framed = await frameShape(scene: display(candidate), aspect: aspect),
              !Task.isCancelled else { return nil }
        var recovered = candidate
        recovered.camera = framed
        guard await probeShapeCandidate(scene: display(recovered), minHits: 4,
                                        brightnessFloor: brightnessFloor, aspect: aspect) == .usable,
              !Task.isCancelled else { return nil }
        return recovered
    }

    /// Generates `count` camera-safe, visible, lit shape variations around `base`, preserving camera
    /// framing whenever a usable candidate exists and leaving failed slots as `nil` instead of
    /// duplicating another tile or repeating `base`. Returns `nil` only if cancelled.
    func safeShapeVariations(of base: SceneModel, strength: Mutation.Strength,
                             baseSeed: UInt64, count: Int = 8,
                             aspect: Double = 4.0 / 3.0,
                             shownScene: (@Sendable (SceneModel) -> SceneModel)? = nil) async -> [SceneModel?]? {
        guard count > 0 else { return [] }
        let display = shownScene ?? { $0 }
        let baseline = await shapeProbeBaseline(for: display(base), aspect: aspect)
        var results: [SceneModel?] = []
        results.reserveCapacity(count)
        for slot in 0..<count {
            guard !Task.isCancelled else { return nil }
            let slotSeed = Mutation.variationSeed(baseSeed: baseSeed, slot: slot)
            if let safe = await safeShapeMutation(of: base, strength: strength, seed: slotSeed,
                                                  minHits: baseline.minHits,
                                                  brightnessFloor: baseline.brightnessFloor,
                                                  aspect: aspect, display: display) {
                results.append(safe)
                continue
            }
            guard !Task.isCancelled else { return nil }
            // Extra gentle rescue wave before leaving the slot empty, so tight scenes rarely lose a slot.
            var rescued: SceneModel?
            for extra in 20..<28 {
                guard !Task.isCancelled else { return nil }
                let candidate = Mutation.apply(.shape, strength: .gentle, to: base,
                                               seed: Mutation.retrySeed(for: slotSeed, attempt: extra))
                if await probeShapeCandidate(scene: display(candidate), minHits: min(4, baseline.minHits),
                                             brightnessFloor: baseline.brightnessFloor, aspect: aspect) == .usable {
                    rescued = candidate
                    break
                }
            }
            guard !Task.isCancelled else { return nil }
            results.append(rescued)
        }
        return results
    }

    /// Renders a tiny 16 × 12, 4-sample shaded image at Retina detail (`ThumbnailRenderer.detailHeight`)
    /// through `encodePresent` on a single command buffer and measures how many pixels are visibly lit.
    func probeShadedBrightness(scene: SceneModel, width: Int = 16, height: Int = 12,
                               samples: Int = 4) async -> ShadedBrightness? {
        await ensurePipeline(for: scene.fractal)
        let samples = max(samples, 1)
        guard let accumulation = makeAccumulationIfPossible(width: width, height: height, storageMode: .private),
              let output = device.makeTexture2D(Self.pixelFormat, width: width, height: height,
                                                usage: [.shaderWrite], storageMode: .shared),
              let commandBuffer = commandQueue.makeCommandBuffer()
        else { return nil }
        for index in 0..<samples {
            encodeSample(into: accumulation, sampleIndex: index, on: commandBuffer, scene: scene,
                         debugView: .shaded, detailHeight: ThumbnailRenderer.detailHeight)
        }
        encodePresent(from: accumulation, sampleCount: samples, into: output,
                      on: commandBuffer, debugView: .shaded, post: scene.post)
        let failed: Bool = await withCheckedContinuation { continuation in
            commandBuffer.addCompletedHandler { @Sendable buffer in
                continuation.resume(returning: buffer.status == .error)
            }
            commandBuffer.commit()
        }
        guard !failed else { return nil }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        output.getBytes(&bytes, bytesPerRow: width * 4,
                        from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        var litPixels = 0
        var lumaSum = 0.0
        for i in stride(from: 0, to: bytes.count, by: 4) {
            let b = bytes[i]
            let g = bytes[i + 1]
            let r = bytes[i + 2]
            if max(r, max(g, b)) >= 20 { litPixels += 1 }
            lumaSum += (0.2126 * Double(r) + 0.7152 * Double(g) + 0.0722 * Double(b)) / 255.0
        }
        return ShadedBrightness(litPixels: litPixels, meanLuma: lumaSum / Double(width * height))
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
    /// its values row by row. Nil if the GPU can't take it. Every probe goes through here, so the
    /// kernel is compiled off the main thread here: Frame Shape and Get Out turn a scene's tiling
    /// off, which can need a kernel the window never drew with.
    private func probe(scene: SceneModel, camera: CameraUniforms, width: Int, height: Int,
                       detailHeight: Float = 0, shapeAlone: Bool = true) async -> [Float]? {
        var scene = scene
        if shapeAlone { scene.ground.isShown = false }
        await ensurePipeline(for: scene.fractal)
        guard let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }
        let picture = makeAccumulation(width: width, height: height, storageMode: .shared)
        encodeSample(into: picture, sampleIndex: 0, on: commandBuffer, scene: scene, debugView: .focusProbe,
                     camera: camera, detailHeight: detailHeight)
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
