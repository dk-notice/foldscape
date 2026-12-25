/// Keeping Studio mutations usable: the rules for which candidate to try next. A mutated shape
/// or look is shown only if small probe pictures say it is usable (the camera isn't inside the
/// solid, the shape is still in view, the picture hasn't gone black). A candidate that fails is
/// re-rolled with the next seed, then more gently, then reframed (`docs/features/studio.md`).
///
/// The rules are here; the pictures are the renderer's (`Renderer+SafeMutation`), handed in as
/// closures, so this file knows nothing of Metal and a test can answer the probes itself. Not
/// `nonisolated` like the model's values: it awaits probes that run on the main actor.
enum MutationSearch {
    /// Coarse brightness of a small shaded picture of a scene, as shown on screen.
    nonisolated struct ShadedBrightness {
        /// Pixels with `max(r, g, b) >= 20` on the 0–255 sRGB scale (clearly visible above black).
        var litPixels: Int
        /// Mean Rec. 709 luma (`Y'`) computed over the encoded sRGB bytes, in 0...1.
        var meanLuma: Double
    }

    /// Minimum shaded brightness required so a mutation neither extinguishes the scene to pitch
    /// black nor collapses an emissive/lit specimen into an unlit wall.
    nonisolated struct BrightnessFloor {
        var minLitPixels: Int
        var minMeanLuma: Double

        static let none = BrightnessFloor(minLitPixels: 0, minMeanLuma: 0)
        static let recovery = BrightnessFloor(minLitPixels: 4, minMeanLuma: 0.01)

        var isActive: Bool { minLitPixels > 0 || minMeanLuma > 0 }

        func passes(_ brightness: ShadedBrightness) -> Bool {
            brightness.litPixels >= minLitPixels && brightness.meanLuma >= minMeanLuma
        }

        /// The floor a candidate must keep, given how bright the scene it started from is.
        static func keeping(_ base: ShadedBrightness) -> BrightnessFloor {
            // If the user's current view is already pitch black, don't block mutations from recovering it.
            guard base.litPixels >= 4 else { return .none }
            return BrightnessFloor(
                minLitPixels: min(10, max(4, base.litPixels / 3)),
                minMeanLuma: min(0.03, base.meanLuma * 0.25)
            )
        }
    }

    /// Result of probing a candidate shape mutation from the scene's camera.
    nonisolated enum ShapeCandidateState {
        case usable        // camera (and DoF lens disc) outside, fractal clearly visible and lit
        case cameraInside  // camera or DoF lens disc starts inside the solid (would render red)
        case notVisible    // fractal vanished, shifted out of frame, or rendered pitch black
    }

    /// How many probe rays must hit a candidate, given how many hit the scene it started from.
    /// Scaled to small/distant shapes (1…7 hits on the ~192-pixel grid) so valid in-frame
    /// mutations aren't all rejected, while keeping 4 when `baseHits == 0` (off-screen or empty
    /// base) so recovery still reframes onto a clearly visible solid.
    nonisolated static func minHits(forBaseHits baseHits: Int) -> Int {
        if baseHits == 0 {
            4
        } else if baseHits < 8 {
            max(1, baseHits / 2)
        } else {
            min(12, baseHits / 2)
        }
    }

    /// The pictures a shape search asks for, each of a scene as shown.
    struct ShapeProbes {
        /// Whether a candidate is usable, needing at least `minHits` probe rays on the shape.
        var state: (SceneModel, _ minHits: Int) async -> ShapeCandidateState
        /// A camera backed out of the solid, if there is a way out.
        var getOut: (SceneModel) async -> OrbitCamera?
        /// A camera that frames the whole shape.
        var frameShape: (SceneModel) async -> OrbitCamera?
    }

    /// A `.surface` or `.light` mutation that doesn't extinguish the scene to black (swinging the
    /// sun behind a dark-sky fractal, dropping its elevation below the horizon): up to 8 seeds at
    /// `strength`, then 4 gentle ones. Nil if none passes, or if cancelled. `display` turns a
    /// candidate into the scene shown (an active Mixer blend); `prepare` runs once before the
    /// first probe.
    static func look(_ scope: Mutation.Scope, of base: SceneModel, strength: Mutation.Strength,
                     seed: UInt64, brightnessFloor: BrightnessFloor,
                     display: (SceneModel) -> SceneModel,
                     prepare: () async -> Void,
                     brightness: (SceneModel) async -> ShadedBrightness?) async -> SceneModel? {
        let primary = Mutation.apply(scope, strength: strength, to: base, seed: seed)
        guard brightnessFloor.isActive else { return primary }
        await prepare()

        let primaryAttempts = 8
        let gentleFallbackAttempts = strength == .gentle ? 0 : 4

        // Attempt 0 is `primary` again: `retrySeed` leaves the seed alone there.
        for attempt in 0..<(primaryAttempts + gentleFallbackAttempts) {
            guard !Task.isCancelled else { return nil }
            let candidate = Mutation.apply(scope, strength: attempt < primaryAttempts ? strength : .gentle,
                                           to: base, seed: Mutation.retrySeed(for: seed, attempt: attempt))
            if let found = await brightness(display(candidate)), brightnessFloor.passes(found) {
                return candidate
            }
        }
        return nil
    }

    /// `count` look mutations, one seed per slot, each found by `look` (`look(_:of:…)` with the
    /// slot's seed); a slot with no usable candidate stays nil instead of repeating another. Nil
    /// only if cancelled.
    static func lookVariations(baseSeed: UInt64, count: Int,
                               look: (_ slotSeed: UInt64) async -> SceneModel?) async -> [SceneModel?]? {
        var results: [SceneModel?] = []
        results.reserveCapacity(count)
        for slot in 0..<count {
            guard !Task.isCancelled else { return nil }
            let safe = await look(Mutation.variationSeed(baseSeed: baseSeed, slot: slot))
            guard !Task.isCancelled else { return nil }
            results.append(safe)
        }
        return results
    }

    /// A shape mutation of `base` that keeps the camera outside the fractal and the fractal
    /// visible and lit in frame (nil if cancelled or if no visible shape could be found):
    /// 1. Up to 10 deterministic seeds at `strength` (keeps exact camera framing).
    /// 2. If `strength != .gentle`, up to 6 `.gentle` seeds (keeps exact framing in tight views).
    /// 3. Last resort: if a candidate enclosed the camera, back it out (`getOut`, or `frameShape`
    ///    if backing out still leaves it off-screen); otherwise try `frameShape` on the first
    ///    primary and gentle candidates in case the shape shifted out of view. Every fallback
    ///    camera is probed again before returning; nil rather than stranding the user in a dead,
    ///    empty, or red scene.
    static func shape(of base: SceneModel, strength: Mutation.Strength, seed: UInt64, minHits: Int,
                      display: (SceneModel) -> SceneModel, probes: ShapeProbes) async -> SceneModel? {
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
            switch await probes.state(display(candidate), minHits) {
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
            if let backedOut = await probes.getOut(display(inside)) {
                inside.camera = backedOut
                guard !Task.isCancelled else { return nil }
                if await probes.state(display(inside), 4) == .usable {
                    return inside
                }
            }
            if let framed = await framedFallback(for: inside, display: display, probes: probes) { return framed }
        }
        // Try reframing unique remaining fallback candidates (primary, then gentle) in case the
        // first candidate vanished while a gentler one is a solid shifted off-screen.
        var tried: [SceneModel] = firstInsideCandidate.map { [$0] } ?? []
        for candidate in [firstCandidate, firstGentleCandidate].compactMap(\.self) {
            guard !Task.isCancelled else { return nil }
            if tried.contains(candidate) { continue }
            tried.append(candidate)
            if let framed = await framedFallback(for: candidate, display: display, probes: probes) { return framed }
        }
        return nil
    }

    private static func framedFallback(for candidate: SceneModel, display: (SceneModel) -> SceneModel,
                                       probes: ShapeProbes) async -> SceneModel? {
        guard !Task.isCancelled, let framed = await probes.frameShape(display(candidate)),
              !Task.isCancelled else { return nil }
        var recovered = candidate
        recovered.camera = framed
        guard await probes.state(display(recovered), 4) == .usable,
              !Task.isCancelled else { return nil }
        return recovered
    }

    /// `count` camera-safe, visible, lit shape variations around `base`, preserving camera
    /// framing whenever a usable candidate exists and leaving failed slots as nil instead of
    /// duplicating another tile or repeating `base`. Nil only if cancelled.
    static func shapeVariations(of base: SceneModel, strength: Mutation.Strength, baseSeed: UInt64,
                                count: Int, minHits: Int,
                                display: (SceneModel) -> SceneModel, probes: ShapeProbes) async -> [SceneModel?]? {
        var results: [SceneModel?] = []
        results.reserveCapacity(count)
        for slot in 0..<count {
            guard !Task.isCancelled else { return nil }
            let slotSeed = Mutation.variationSeed(baseSeed: baseSeed, slot: slot)
            if let safe = await shape(of: base, strength: strength, seed: slotSeed, minHits: minHits,
                                      display: display, probes: probes) {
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
                if await probes.state(display(candidate), min(4, minHits)) == .usable {
                    rescued = candidate
                    break
                }
            }
            guard !Task.isCancelled else { return nil }
            results.append(rescued)
        }
        return results
    }
}
