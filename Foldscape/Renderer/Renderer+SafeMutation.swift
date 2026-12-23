import Metal
import simd

/// Keeping Studio mutations usable: before a mutated shape or look is shown, small probe
/// pictures check that the camera isn't inside the solid, that the shape is still in view, and
/// that the picture hasn't gone black. A candidate that fails is re-rolled with the next seed,
/// then more gently, then reframed (`docs/features/studio.md`). The probes themselves are in
/// `Renderer+CameraProbes`.
extension Renderer {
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
    static func safeAspect(_ aspect: Double) -> Double {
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

        // Attempt 0 is `primary` again: `retrySeed` leaves the seed alone there.
        for attempt in 0..<(primaryAttempts + gentleFallbackAttempts) {
            guard !Task.isCancelled else { return nil }
            let candidate = Mutation.apply(scope, strength: attempt < primaryAttempts ? strength : .gentle,
                                           to: base, seed: Mutation.retrySeed(for: seed, attempt: attempt))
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
        for attempt in 0..<(primaryAttempts + gentleFallbackAttempts) {
            guard !Task.isCancelled else { return nil }
            let isGentle = attempt >= primaryAttempts
            let candidate = Mutation.apply(.shape, strength: isGentle ? .gentle : strength, to: base,
                                           seed: Mutation.retrySeed(for: seed, attempt: attempt))
            if isGentle {
                if firstGentleCandidate == nil { firstGentleCandidate = candidate }
            } else if firstCandidate == nil {
                firstCandidate = candidate
            }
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
                      on: commandBuffer, debugView: .shaded, post: scene.post,
                      focusRatio: Float(scene.lens.focus))
        guard await commandBuffer.commitAndWait().error == nil else { return nil }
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
}
