import Metal
import simd

/// Keeping Studio mutations usable: the probe pictures that say whether a mutated shape or look
/// can be shown (the camera isn't inside the solid, the shape is still in view, the picture
/// hasn't gone black). Which candidate to try next, and when to give up, is `MutationSearch`
/// (`Model/`); the functions here measure, and hand it their probes
/// (`docs/features/studio.md`). The camera probes themselves are in `Renderer+CameraProbes`.
extension Renderer {
    /// Coarse shaded-frame brightness measured on an aspect-matched (~192-pixel, exact `16 × 12` at
    /// `4:3`), 4-sample presented render at Retina detail (`ThumbnailRenderer.detailHeight`), matching
    /// the actual sRGB pixels shown on screen.
    typealias ShadedBrightness = MutationSearch.ShadedBrightness
    typealias BrightnessFloor = MutationSearch.BrightnessFloor
    typealias ShapeCandidateState = MutationSearch.ShapeCandidateState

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
        let minHits = MutationSearch.minHits(forBaseHits: basePicture.hits.count)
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
        return .keeping(baseBrightness)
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
        case .surface, .colours, .finish, .light:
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
        case .surface, .colours, .finish, .light:
            let display = shownScene ?? { $0 }
            let floor: BrightnessFloor
            if let brightnessFloorOverride {
                floor = brightnessFloorOverride
            } else {
                floor = await brightnessFloor(for: display(base), aspect: aspect)
            }
            return await MutationSearch.lookVariations(baseSeed: baseSeed, count: count) { slotSeed in
                await self.safeLookMutation(scope: scope, of: base, strength: strength,
                                            seed: slotSeed, brightnessFloor: floor,
                                            aspect: aspect, shownScene: shownScene)
            }
        }
    }

    /// A `.surface` or `.light` mutation that doesn't extinguish the scene to black
    /// (`MutationSearch.look`), judged by `probeShadedBrightness` unless a test gives its own probe.
    func safeLookMutation(scope: Mutation.Scope, of base: SceneModel, strength: Mutation.Strength,
                          seed: UInt64, brightnessFloor: BrightnessFloor,
                          aspect: Double = 4.0 / 3.0,
                          shownScene: (@Sendable (SceneModel) -> SceneModel)? = nil,
                          brightnessProbe: ((SceneModel) async -> ShadedBrightness?)? = nil) async -> SceneModel? {
        let display = shownScene ?? { $0 }
        let grid = Self.probeGridSize(for: aspect)
        return await MutationSearch.look(
            scope, of: base, strength: strength, seed: seed, brightnessFloor: brightnessFloor, display: display,
            prepare: { if brightnessProbe == nil { await self.ensurePipeline(for: display(base).fractal) } },
            brightness: brightnessProbe ?? {
                await self.probeShadedBrightness(scene: $0, width: grid.x, height: grid.y)
            })
    }

    /// A shape mutation of `base` that keeps the camera outside the fractal and the fractal
    /// visible and lit in frame (`MutationSearch.shape`), measured against `base` as shown.
    func safeShapeMutation(of base: SceneModel, strength: Mutation.Strength, seed: UInt64,
                           aspect: Double = 4.0 / 3.0,
                           shownScene: (@Sendable (SceneModel) -> SceneModel)? = nil) async -> SceneModel? {
        let display = shownScene ?? { $0 }
        let baseline = await shapeProbeBaseline(for: display(base), aspect: aspect)
        return await MutationSearch.shape(of: base, strength: strength, seed: seed, minHits: baseline.minHits,
                                          display: display,
                                          probes: shapeProbes(brightnessFloor: baseline.brightnessFloor, aspect: aspect))
    }

    /// `count` camera-safe, visible, lit shape variations around `base`
    /// (`MutationSearch.shapeVariations`), all measured against the same baseline.
    func safeShapeVariations(of base: SceneModel, strength: Mutation.Strength,
                             baseSeed: UInt64, count: Int = 8,
                             aspect: Double = 4.0 / 3.0,
                             shownScene: (@Sendable (SceneModel) -> SceneModel)? = nil) async -> [SceneModel?]? {
        guard count > 0 else { return [] }
        let display = shownScene ?? { $0 }
        let baseline = await shapeProbeBaseline(for: display(base), aspect: aspect)
        return await MutationSearch.shapeVariations(
            of: base, strength: strength, baseSeed: baseSeed, count: count, minHits: baseline.minHits,
            display: display, probes: shapeProbes(brightnessFloor: baseline.brightnessFloor, aspect: aspect))
    }

    /// The renderer's pictures, as a shape search asks for them.
    private func shapeProbes(brightnessFloor: BrightnessFloor, aspect: Double) -> MutationSearch.ShapeProbes {
        MutationSearch.ShapeProbes(
            state: { scene, minHits in
                await self.probeShapeCandidate(scene: scene, minHits: minHits,
                                               brightnessFloor: brightnessFloor, aspect: aspect)
            },
            getOut: { await self.getOut(scene: $0) },
            frameShape: { await self.frameShape(scene: $0, aspect: aspect) })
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
