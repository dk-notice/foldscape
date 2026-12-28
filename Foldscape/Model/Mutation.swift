import Foundation
import simd

/// Deterministic, scoped scene mutations for visual exploration (3×3 Variations grid and
/// per-tab Mutate buttons). Pure model logic: no SwiftUI, no Metal, always returns a clamped
/// `SceneModel`, and preserves camera framing and unaffected sections.
nonisolated enum Mutation {
    /// What a mutation may change. Colors and Finish are Surface's two halves (step 70c): Colors
    /// moves the palette and where it lands and keeps the finish, Finish does the reverse.
    enum Scope: String, CaseIterable, Equatable, Sendable {
        case shape
        case surface
        /// Spelled as on screen: the raw value is the control channel's word.
        case colours = "colors"
        case finish
        case light

        var name: String {
            switch self {
            case .shape: "Shape"
            case .surface: "Surface"
            case .colours: "Colors"
            case .finish: "Finish"
            case .light: "Light"
            }
        }

        var actionName: String { "Mutate \(name)" }

        /// Whether it changes the material: Surface or one of its halves.
        var isSurface: Bool { Self.surfaceScopes.contains(self) }

        /// Surface and its two halves, in the order the Mutate bar offers them.
        static let surfaceScopes: [Scope] = [.surface, .colours, .finish]
    }

    enum Strength: String, CaseIterable, Equatable, Sendable {
        case gentle
        case medium
        case wild

        var name: String {
            switch self {
            case .gentle: "Gentle"
            case .medium: "Medium"
            case .wild: "Wild"
            }
        }

        /// Relative magnitude multiplier used across parameter nudges.
        fileprivate var factor: Double {
            switch self {
            case .gentle: 0.35
            case .medium: 0.75
            case .wild: 1.5
            }
        }
    }

    /// Generates `count` distinct mutations around `scene` (default 8, for the 3×3 Variations grid).
    static func variations(of scene: SceneModel, scope: Scope, strength: Strength,
                           baseSeed: UInt64, count: Int = 8) -> [SceneModel] {
        (0..<max(count, 0)).map { index in
            let seed = variationSeed(baseSeed: baseSeed, slot: index)
            return apply(scope, strength: strength, to: scene, seed: seed)
        }
    }

    /// Deterministic seed for tile `slot` and retry `attempt`. `attempt == 0` is the primary slot
    /// seed; retries mix in an independent SplitMix64 constant so slots explore disjoint candidates.
    static func variationSeed(baseSeed: UInt64, slot: Int, attempt: Int = 0) -> UInt64 {
        // Mix index with SplitMix64 golden-ratio constant so adjacent tiles explore independent axes.
        let slotSeed = baseSeed &+ UInt64(slot + 1) &* 0x9E37_79B9_7F4A_7C15
        return retrySeed(for: slotSeed, attempt: attempt)
    }

    /// Deterministic retry seed derived from `seed` for camera-safe shape re-rolls.
    /// `attempt == 0` returns `seed` unchanged.
    static func retrySeed(for seed: UInt64, attempt: Int) -> UInt64 {
        guard attempt > 0 else { return seed }
        let mixed = seed ^ (UInt64(attempt) &* 0xBF58_476D_1CE4_E5B9)
        return mixed ^ (mixed >> 30)
    }

    /// Returns a mutated copy of `scene` modifying only `scope` at `strength`, using `seed`.
    static func apply(_ scope: Scope, strength: Strength, to scene: SceneModel, seed: UInt64) -> SceneModel {
        var rng = SplitMix64(seed: seed)
        var result = scene
        switch scope {
        case .shape:
            result.fractal = mutateFractal(scene.fractal, strength: strength, rng: &rng)
        case .surface:
            result.material = mutateMaterial(scene.material, strength: strength, rng: &rng)
        case .colours:
            // The colour half of the Surface mutation this seed gives.
            let mutated = mutateMaterial(scene.material, strength: strength, rng: &rng)
            result.material = colourPlacement(of: mutated, in: scene.material.clamped())
        case .finish:
            // The other half, and then the finish effects a Surface mutation leaves alone.
            let mutated = mutateMaterial(scene.material, strength: strength, rng: &rng)
            result.material = mutateFinishExtras(colourPlacement(of: scene.material.clamped(), in: mutated),
                                                 from: scene.material.clamped(), strength: strength, rng: &rng)
        case .light:
            result.lighting = mutateLighting(scene.lighting, strength: strength, rng: &rng)
        }
        return result.clamped()
    }

    /// Clamps `proposed` to `band` widened to include `current`, so a mutation never snaps an
    /// existing value inward when the scene starts outside the typical mutation band.
    /// The enclosing `.clamped()` still enforces the model's hard limits.
    private static func clampNudge(_ proposed: Double, from current: Double,
                                   band: ClosedRange<Double>) -> Double {
        proposed.clamped(to: min(band.lowerBound, current)...max(band.upperBound, current))
    }

    private static func clampNudge(_ proposed: SIMD3<Double>, from current: SIMD3<Double>,
                                   band: ClosedRange<Double>) -> SIMD3<Double> {
        SIMD3(
            clampNudge(proposed.x, from: current.x, band: band),
            clampNudge(proposed.y, from: current.y, band: band),
            clampNudge(proposed.z, from: current.z, band: band)
        )
    }

    // MARK: Shape

    private static func mutateFractal(_ fractal: Fractal, strength: Strength, rng: inout SplitMix64) -> Fractal {
        var f = fractal
        let k = strength.factor

        // Keep scale in a solid, readable band unless the source is already near 1 (megastructure-style).
        if f.scale > 1.15 {
            let delta = rng.signed() * 0.24 * k
            f.scale = clampNudge(f.scale + delta, from: f.scale, band: 1.35...2.92)
        } else {
            f.scale = (f.scale + rng.signed() * 0.08 * k).clamped(to: Fractal.scaleRange)
        }

        // Check whether the original centre lies inside its folded wedge so we can keep it solid.
        let startedInsideWedge = f.planes.allSatisfy { simd_dot(f.centre, $0.normal) - $0.offset >= -1e-6 }

        // Nudge fold-plane offsets (Step 49) on 1–2 planes for cratered/hollow sculptural variety.
        if !f.planes.isEmpty {
            let offsetCount = strength == .gentle ? 1 : min(2, f.planes.count)
            for _ in 0..<offsetCount {
                let index = rng.int(in: 0..<f.planes.count)
                let delta = rng.signed() * 0.18 * k
                f.planes[index].offset = clampNudge(f.planes[index].offset + delta,
                                                    from: f.planes[index].offset, band: -0.6...0.6)
            }
            // Medium and Wild also tilt a fold plane slightly; Gentle keeps mirror normals crisp.
            if strength != .gentle {
                let index = rng.int(in: 0..<f.planes.count)
                let angleStep = strength == .medium ? 6.0 : 16.0
                f.planes[index].azimuth = (f.planes[index].azimuth + rng.signed() * angleStep)
                    .clamped(to: FoldPlane.azimuthRange)
                f.planes[index].elevation = (f.planes[index].elevation + rng.signed() * (angleStep * 0.7))
                    .clamped(to: FoldPlane.elevationRange)
            }
        }

        // Nudge centre while preserving solid wedge placement when the original sat in its wedge.
        let centreStep = 0.22 * k
        var centre = f.centre + rng.signedVector() * centreStep
        if startedInsideWedge {
            centre = Fractal.foldPoint(centre, through: f.planes, passes: max(f.foldPasses, 2))
        }
        f.centre = centre.clampedComponents(to: Fractal.centreRange)

        // Subtle pre/post rotation twists create dramatic sculptural families without moving the camera.
        let rotStep = 16.0 * k
        f.preTransform.rotation = clampNudge(
            f.preTransform.rotation + rng.signedVector() * rotStep,
            from: f.preTransform.rotation, band: -45...45
        )
        if strength != .gentle {
            let postStep = 12.0 * k
            f.postTransform.rotation = clampNudge(
                f.postTransform.rotation + rng.signedVector() * postStep,
                from: f.postTransform.rotation, band: -45...45
            )
        }

        // Subtle base-shape size nudge.
        let sizeFactor = exp(rng.signed() * 0.14 * k)
        f.shape.size = clampNudge(f.shape.size * sizeFactor, from: f.shape.size, band: 0.15...1.6)

        // If box or sphere folds are already enabled, nudge their parameters cleanly too.
        if f.boxFold {
            f.boxFoldLimit = clampNudge(f.boxFoldLimit * exp(rng.signed() * 0.2 * k),
                                        from: f.boxFoldLimit, band: 0.35...2.5)
        }
        if f.sphereFold {
            f.sphereOuterRadius = clampNudge(f.sphereOuterRadius * exp(rng.signed() * 0.18 * k),
                                             from: f.sphereOuterRadius, band: 0.4...2.5)
            let innerUpper = f.sphereOuterRadius.clamped(to: Fractal.sphereRadiusRange)
            let innerLower = min(0.1, min(f.sphereInnerRadius, innerUpper))
            f.sphereInnerRadius = (f.sphereInnerRadius * exp(rng.signed() * 0.2 * k)).clamped(to: innerLower...innerUpper)
        }
        // Nudge active smooth folding cleanly while keeping sharp shapes crisp by default.
        if f.foldSmoothness > 0 {
            f.foldSmoothness = clampNudge(f.foldSmoothness + rng.signed() * 0.12 * k,
                                          from: f.foldSmoothness, band: 0.01...0.6)
        }
        // Keep uncut scenes intact; when a cutout is already active, nudge its depth or cavity gently.
        switch f.cutout.kind {
        case .off:
            break
        case .slice:
            f.cutout.offset = clampNudge(f.cutout.offset + rng.signed() * 0.35 * k,
                                         from: f.cutout.offset, band: -1.5...1.5)
            if strength != .gentle {
                f.cutout.azimuth = Cutout.wrappedAzimuth(f.cutout.azimuth + rng.signed() * 18 * k)
                f.cutout.elevation = (f.cutout.elevation + rng.signed() * 12 * k).clamped(to: Cutout.elevationRange)
            }
        case .sphere:
            f.cutout.radius = clampNudge(f.cutout.radius * exp(rng.signed() * 0.18 * k),
                                         from: f.cutout.radius, band: 0.25...2.2)
            let centerStep = 0.2 * k
            f.cutout.center = clampNudge(
                f.cutout.center + rng.signedVector() * centerStep,
                from: f.cutout.center, band: -2.0...2.0
            )
        }
        // Keep 3D scenes 3D; when 4D slice is already on, explore unfold, slice W, center w and 4D tilt.
        if f.slice4D.isEnabled {
            f.slice4D.foldAngle = (f.slice4D.foldAngle + rng.signed() * 45 * k).clamped(to: Slice4D.angleRange)
            f.slice4D.sliceW = clampNudge(f.slice4D.sliceW + rng.signed() * 0.35 * k,
                                          from: f.slice4D.sliceW, band: -1.5...1.5)
            f.slice4D.centreW = clampNudge(f.slice4D.centreW + rng.signed() * 0.25 * k,
                                           from: f.slice4D.centreW, band: 0...1.5)
            if strength != .gentle {
                let tiltStep = 25 * k
                f.slice4D.xw = (f.slice4D.xw + rng.signed() * tiltStep).clamped(to: Slice4D.angleRange)
                f.slice4D.yw = (f.slice4D.yw + rng.signed() * tiltStep).clamped(to: Slice4D.angleRange)
                f.slice4D.zw = (f.slice4D.zw + rng.signed() * tiltStep).clamped(to: Slice4D.angleRange)
            }
        }

        return f.clamped()
    }

    // MARK: Surface

    private static func mutateMaterial(_ material: Material, strength: Strength, rng: inout SplitMix64) -> Material {
        var m = material.clamped()
        let k = strength.factor

        // Coherent Oklab hue rotation keeps palettes harmonious rather than clashing.
        let hueAngle = rng.signed() * (strength == .gentle ? 0.32 : strength == .medium ? 0.9 : 2.5)
        let chromaScale = exp(rng.signed() * 0.22 * k)
        let lightnessShift = rng.signed() * 0.08 * k

        func shiftColour(_ linear: SIMD3<Double>, rng: inout SplitMix64) -> SIMD3<Double> {
            let lab = Oklab.fromLinear(linear)
            let c = cos(hueAngle), s = sin(hueAngle)
            let jitter = rng.signed() * 0.03 * k
            let a = (lab.y * c - lab.z * s) * chromaScale + jitter
            let b = (lab.y * s + lab.z * c) * chromaScale + rng.signed() * 0.03 * k
            let l = (lab.x + lightnessShift + rng.signed() * 0.04 * k).clamped(to: 0.08...0.95)
            return Oklab.toLinear([l, a, b]).clampedComponents(to: Material.colourRange)
        }

        for i in 0..<m.gradientColours.count {
            m.gradientColours[i] = shiftColour(m.gradientColours[i], rng: &rng)
        }
        m.top = shiftColour(m.top, rng: &rng)

        // Gradient offset & repeat.
        let offsetShift = rng.signed() * 0.28 * k
        m.gradientOffset = (m.gradientOffset + offsetShift).truncatingRemainder(dividingBy: 1)
        if m.gradientOffset < 0 { m.gradientOffset += 1 }
        m.gradientRepeat = clampNudge(m.gradientRepeat * exp(rng.signed() * 0.45 * k),
                                      from: m.gradientRepeat, band: 0.25...6)

        // Finish nudges (keep matte scenes mostly matte on Gentle, open up more on Medium/Wild).
        m.roughness = clampNudge(m.roughness + rng.signed() * 0.22 * k, from: m.roughness, band: 0.08...1.0)
        if m.metal > 0.01 || strength == .wild {
            m.metal = (m.metal + rng.signed() * 0.25 * k).clamped(to: Material.amountRange)
        }
        if m.coat > 0.01 || strength != .gentle {
            m.coat = (m.coat + rng.signed() * 0.25 * k).clamped(to: Material.amountRange)
        }

        // A driven channel shows its driver's Low and High instead of the value above. Drawn only for
        // drivers that are on, so a scene without any mutates as it always did for the same seed.
        func nudgeOutputs(of driver: inout MaterialDriver, by step: Double, band: ClosedRange<Double>) {
            guard driver.isEnabled else { return }
            driver.low = clampNudge(driver.low + rng.signed() * step, from: driver.low, band: band)
            driver.high = clampNudge(driver.high + rng.signed() * step, from: driver.high, band: band)
        }
        nudgeOutputs(of: &m.roughnessDriver, by: 0.22 * k, band: 0.08...1.0)
        nudgeOutputs(of: &m.metalDriver, by: 0.25 * k, band: Material.amountRange)
        nudgeOutputs(of: &m.coatDriver, by: 0.25 * k, band: Material.amountRange)
        // The mask's accent finish moves like the base finish it stands beside. Drawn only while
        // the mask is on, for the same reason.
        if m.mask.isEnabled {
            m.mask.roughness = clampNudge(m.mask.roughness + rng.signed() * 0.22 * k, from: m.mask.roughness, band: 0.08...1.0)
            // As for the base: no metal or coat where the accent has none, but on the strengths
            // that add them to the base too.
            if m.mask.metal > 0.01 || strength == .wild {
                m.mask.metal = (m.mask.metal + rng.signed() * 0.25 * k).clamped(to: Material.amountRange)
            }
            if m.mask.coat > 0.01 || strength != .gentle {
                m.mask.coat = (m.mask.coat + rng.signed() * 0.25 * k).clamped(to: Material.amountRange)
            }
        }

        // Preserve emissive scenes' glow character by gently scaling active emissions.
        if m.hasActiveEmission {
            let factor = exp(rng.signed() * 0.35 * k)
            func scaled(_ emission: Double) -> Double {
                // From 0.005: the Emission driver's High starts at 0.025 (step 70-2b), and a
                // glow there must be able to dim as well as brighten.
                emission > 0 ? clampNudge(emission * factor, from: emission, band: 0.005...24) : 0
            }
            m.gradientEmissions = m.gradientEmissions.map(scaled)
            if m.emissionDriver.isEnabled {
                m.emissionDriver.low = scaled(m.emissionDriver.low)
                m.emissionDriver.high = scaled(m.emissionDriver.high)
            }
        }

        // Wild surface mutations may also explore another structural gradient driver.
        if strength == .wild && rng.unit() < 0.45 {
            let sources = Material.GradientSource.allCases
            m.gradientSource = sources[rng.int(in: 0..<sources.count)]
            m.gradientSourceMorph = nil
        }

        return m.clamped()
    }

    /// `material` with the palette and where it lands taken from `other`: every colour setting a
    /// Surface mutation moves. The rest of a Surface mutation is its finish half.
    private static func colourPlacement(of other: Material, in material: Material) -> Material {
        var m = material
        m.gradientColours = other.gradientColours
        m.top = other.top
        m.gradientOffset = other.gradientOffset
        m.gradientRepeat = other.gradientRepeat
        m.gradientSource = other.gradientSource
        m.gradientSourceMorph = other.gradientSourceMorph
        return m
    }

    /// Sheen, micro-bump and the three light-through effects, each only where it is already on:
    /// a Surface mutation never touches them (the Surface review, UI-032), and a scene without
    /// them keeps none. The lower end of each band is above zero, so a nudge never switches an
    /// effect off.
    private static func mutateFinishExtras(_ material: Material, from original: Material,
                                           strength: Strength, rng: inout SplitMix64) -> Material {
        var m = material
        let k = strength.factor
        let on = 0.01

        // A Surface mutation's Roughness nudge is lost when it pushes against the end of its band:
        // on a matte scene (Roughness 1) half the time. There the colors still changed; here
        // nothing else may, and Mutate Finish would hand back the scene as it was. So a lost
        // nudge turns inward, by at least a quarter of the step.
        if !m.roughnessDriver.isEnabled, m.roughness == original.roughness {
            let step = max(abs(rng.signed()), 0.25) * 0.22 * k
            m.roughness = (m.roughness >= 0.5 ? m.roughness - step : m.roughness + step)
                .clamped(to: Material.amountRange)
        }

        func nudge(_ value: inout Double, by step: Double, band: ClosedRange<Double>) {
            value = clampNudge(value + rng.signed() * step * k, from: value, band: band)
        }
        func scale(_ value: inout Double, by step: Double, band: ClosedRange<Double>) {
            value = clampNudge(value * exp(rng.signed() * step * k), from: value, band: band)
        }

        if m.coat > on || m.coatDriver.isEnabled || (m.mask.isEnabled && m.mask.coat > on) {
            nudge(&m.coatRoughness, by: 0.2, band: Material.amountRange)
        }
        if m.sheen > on {
            nudge(&m.sheen, by: 0.25, band: 0.05...1)
            nudge(&m.sheenRoughness, by: 0.2, band: Material.amountRange)
        }
        if m.bump > on {
            scale(&m.bump, by: 0.45, band: 0.05...1)
            scale(&m.bumpSize, by: 0.35, band: Material.bumpSizeRange)
        }
        if m.translucency > on {
            nudge(&m.translucency, by: 0.25, band: 0.05...1)
            scale(&m.translucencyDepth, by: 0.4, band: Material.translucencyDepthRange)
        }
        if m.transmission > on {
            nudge(&m.transmission, by: 0.2, band: 0.3...1)
            scale(&m.absorptionDepth, by: 0.4, band: Material.absorptionDepthRange)
        }
        if m.subsurface > on {
            nudge(&m.subsurface, by: 0.25, band: 0.05...1)
            scale(&m.subsurfaceDepth, by: 0.4, band: Material.subsurfaceDepthRange)
        }
        return m.clamped()
    }

    // MARK: Light

    private static func mutateLighting(_ lighting: Lighting, strength: Strength, rng: inout SplitMix64) -> Lighting {
        var l = lighting.clamped()
        let k = strength.factor

        // Sun direction, size, and brightness.
        let azStep = 65.0 * k
        let elStep = 28.0 * k
        l.sunAzimuth += rng.signed() * azStep
        let minElevation = (l.effectiveSkyBrightness < 0.08 && l.lights.isEmpty)
            ? min(l.sunElevation, 5)
            : min(l.sunElevation, -5)
        l.sunElevation = clampNudge(l.sunElevation + rng.signed() * elStep,
                                    from: l.sunElevation, band: minElevation...85)
        l.sunSize = clampNudge(max(l.sunSize, 0.5) * exp(rng.signed() * 0.65 * k),
                               from: l.sunSize, band: 0.2...25)
        l.sunBrightness = clampNudge(l.sunBrightness * exp(rng.signed() * 0.4 * k),
                                     from: l.sunBrightness, band: 0.2...10)
        l.skyBrightness = clampNudge(l.skyBrightness * exp(rng.signed() * 0.45 * k),
                                     from: l.skyBrightness, band: 0.0...4)

        // Coherent color-temperature / tint shift on sun and sky.
        let hueAngle = rng.signed() * (strength == .gentle ? 0.25 : strength == .medium ? 0.7 : 1.8)
        let lShift = rng.signed() * 0.06 * k
        func tintLight(_ linear: SIMD3<Double>, maxChroma: Double) -> SIMD3<Double> {
            let lab = Oklab.fromLinear(linear)
            let c = cos(hueAngle), s = sin(hueAngle)
            let a = (lab.y * c - lab.z * s).clamped(to: -maxChroma...maxChroma)
            let b = (lab.y * s + lab.z * c).clamped(to: -maxChroma...maxChroma)
            return Oklab.toLinear([(lab.x + lShift).clamped(to: 0.05...1.0), a, b])
                .clampedComponents(to: Lighting.colourRange)
        }
        l.sunColour = tintLight(l.sunColour, maxChroma: 0.14)
        l.skyHorizon = tintLight(l.skyHorizon, maxChroma: 0.16)
        l.skyZenith = tintLight(l.skyZenith, maxChroma: 0.18)

        // Nudge any existing extra lights gently in parallel.
        for i in l.lights.indices {
            if l.lights[i].hasDirection {
                l.lights[i].azimuth += rng.signed() * azStep * 0.8
                l.lights[i].elevation = clampNudge(l.lights[i].elevation + rng.signed() * elStep * 0.8,
                                                   from: l.lights[i].elevation, band: -45...85)
            }
            l.lights[i].brightness = clampNudge(l.lights[i].brightness * exp(rng.signed() * 0.35 * k),
                                                from: l.lights[i].brightness, band: 0.05...8)
        }

        return l.clamped()
    }

    // MARK: Deterministic PRNG

    private struct SplitMix64 {
        private var state: UInt64

        init(seed: UInt64) {
            state = seed == 0 ? 0x243F_6A88_85A3_08D3 : seed
        }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }

        /// Uniform in [0, 1).
        mutating func unit() -> Double {
            Double(next() >> 11) * (1.0 / Double(1 << 53))
        }

        /// Uniform in [-1, 1).
        mutating func signed() -> Double {
            unit() * 2 - 1
        }

        /// Three draws, each uniform in [-1, 1), in x, y, z order.
        mutating func signedVector() -> SIMD3<Double> {
            let x = signed(), y = signed(), z = signed()
            return SIMD3(x, y, z)
        }

        mutating func int(in range: Range<Int>) -> Int {
            guard !range.isEmpty else { return range.lowerBound }
            return range.lowerBound + Int(next() % UInt64(range.count))
        }
    }
}
