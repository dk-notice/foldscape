import Foundation
import simd

/// Deterministic, scoped scene mutations for visual exploration (3×3 Variations grid and
/// per-tab Mutate buttons). Pure model logic: no SwiftUI, no Metal, always returns a clamped
/// `SceneModel`, and preserves camera framing and unaffected sections.
nonisolated enum Mutation {
    enum Scope: String, CaseIterable, Equatable, Sendable {
        case shape
        case surface
        case light

        var name: String {
            switch self {
            case .shape: "Shape"
            case .surface: "Surface"
            case .light: "Light"
            }
        }

        var actionName: String { "Mutate \(name)" }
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
        case .light:
            result.lighting = mutateLighting(scene.lighting, strength: strength, rng: &rng)
        }
        return result.clamped()
    }

    // MARK: Shape

    private static func mutateFractal(_ fractal: Fractal, strength: Strength, rng: inout SplitMix64) -> Fractal {
        var f = fractal
        let k = strength.factor

        // Keep scale in a solid, readable band unless the source is already near 1 (megastructure-style).
        if f.scale > 1.15 {
            let delta = rng.signed() * 0.24 * k
            f.scale = (f.scale + delta).clamped(to: 1.35...2.92)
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
                f.planes[index].offset = (f.planes[index].offset + delta).clamped(to: -0.6...0.6)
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
        var centre = f.centre + SIMD3(rng.signed() * centreStep, rng.signed() * centreStep, rng.signed() * centreStep)
        if startedInsideWedge {
            for _ in 0..<max(f.foldPasses, 2) {
                var folded = false
                for plane in f.planes {
                    let dist = simd_dot(centre, plane.normal) - plane.offset
                    if dist < 0 {
                        centre -= 2 * dist * plane.normal
                        folded = true
                    }
                }
                if !folded { break }
            }
        }
        f.centre = centre.clampedComponents(to: Fractal.centreRange)

        // Subtle pre/post rotation twists create dramatic sculptural families without moving the camera.
        let rotStep = 16.0 * k
        f.preTransform.rotation = (f.preTransform.rotation + SIMD3(
            rng.signed() * rotStep, rng.signed() * rotStep, rng.signed() * rotStep
        )).clampedComponents(to: -45...45)
        if strength != .gentle {
            let postStep = 12.0 * k
            f.postTransform.rotation = (f.postTransform.rotation + SIMD3(
                rng.signed() * postStep, rng.signed() * postStep, rng.signed() * postStep
            )).clampedComponents(to: -45...45)
        }

        // Subtle base-shape size nudge.
        let sizeFactor = exp(rng.signed() * 0.14 * k)
        f.shape.size = (f.shape.size * sizeFactor).clamped(to: 0.15...1.6)

        // If box or sphere folds are already enabled, nudge their parameters cleanly too.
        if f.boxFold {
            f.boxFoldLimit = (f.boxFoldLimit * exp(rng.signed() * 0.2 * k)).clamped(to: 0.35...2.5)
        }
        if f.sphereFold {
            f.sphereOuterRadius = (f.sphereOuterRadius * exp(rng.signed() * 0.18 * k)).clamped(to: 0.4...2.5)
            f.sphereInnerRadius = (f.sphereInnerRadius * exp(rng.signed() * 0.2 * k)).clamped(to: 0.1...f.sphereOuterRadius)
        }
        // Nudge active smooth folding cleanly while keeping sharp shapes crisp by default.
        if f.foldSmoothness > 0 {
            f.foldSmoothness = (f.foldSmoothness + rng.signed() * 0.12 * k).clamped(to: 0.01...0.6)
        }
        // Keep uncut scenes intact; when a cutout is already active, nudge its depth or cavity gently.
        switch f.cutout.kind {
        case .off:
            break
        case .slice:
            f.cutout.offset = (f.cutout.offset + rng.signed() * 0.35 * k).clamped(to: -1.5...1.5)
            if strength != .gentle {
                f.cutout.azimuth = Cutout.wrappedAzimuth(f.cutout.azimuth + rng.signed() * 18 * k)
                f.cutout.elevation = (f.cutout.elevation + rng.signed() * 12 * k).clamped(to: Cutout.elevationRange)
            }
        case .sphere:
            f.cutout.radius = (f.cutout.radius * exp(rng.signed() * 0.18 * k)).clamped(to: 0.25...2.2)
            let centerStep = 0.2 * k
            f.cutout.center = (f.cutout.center + SIMD3(
                rng.signed() * centerStep, rng.signed() * centerStep, rng.signed() * centerStep
            )).clampedComponents(to: -2.0...2.0)
        }
        // Keep 3D scenes 3D; when 4D slice is already on, explore unfold, slice W, center w and 4D tilt.
        if f.slice4D.isEnabled {
            f.slice4D.foldAngle = (f.slice4D.foldAngle + rng.signed() * 45 * k).clamped(to: Slice4D.angleRange)
            f.slice4D.sliceW = (f.slice4D.sliceW + rng.signed() * 0.35 * k).clamped(to: -1.5...1.5)
            f.slice4D.centreW = (f.slice4D.centreW + rng.signed() * 0.25 * k).clamped(to: 0...1.5)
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
        for i in 0..<m.planeColours.count {
            m.planeColours[i] = shiftColour(m.planeColours[i], rng: &rng)
        }
        m.dark = shiftColour(m.dark, rng: &rng)
        m.light = shiftColour(m.light, rng: &rng)
        m.top = shiftColour(m.top, rng: &rng)

        // Gradient offset & repeat.
        let offsetShift = rng.signed() * 0.28 * k
        m.gradientOffset = (m.gradientOffset + offsetShift).truncatingRemainder(dividingBy: 1)
        if m.gradientOffset < 0 { m.gradientOffset += 1 }
        m.gradientRepeat = (m.gradientRepeat * exp(rng.signed() * 0.45 * k)).clamped(to: 0.25...6)

        // Planes detail & soft blending.
        m.foldDetail = (m.foldDetail + rng.signed() * 0.22 * k).clamped(to: Material.amountRange)
        m.foldBlend = (m.foldBlend + rng.signed() * 0.22 * k).clamped(to: Material.amountRange)

        // Finish nudges (keep matte scenes mostly matte on Gentle, open up more on Medium/Wild).
        m.roughness = (m.roughness + rng.signed() * 0.22 * k).clamped(to: 0.08...1.0)
        if m.metal > 0.01 || strength == .wild {
            m.metal = (m.metal + rng.signed() * 0.25 * k).clamped(to: Material.amountRange)
        }
        if m.coat > 0.01 || strength != .gentle {
            m.coat = (m.coat + rng.signed() * 0.25 * k).clamped(to: Material.amountRange)
        }

        // Preserve emissive scenes' glow character by gently scaling active emissions.
        if m.hasActiveEmission {
            let factor = exp(rng.signed() * 0.35 * k)
            m.gradientEmissions = m.gradientEmissions.map { $0 > 0 ? ($0 * factor).clamped(to: 0.2...24) : 0 }
            m.planeEmissions = m.planeEmissions.map { $0 > 0 ? ($0 * factor).clamped(to: 0.2...24) : 0 }
        }

        // Wild surface mutations may also explore another structural gradient driver.
        if strength == .wild && m.gradientAmount > 0.5 && rng.unit() < 0.45 {
            let sources = Material.GradientSource.allCases
            m.gradientSource = sources[rng.int(in: 0..<sources.count)]
            m.gradientSourceMorph = nil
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
        let minElevation = (l.skyBrightness < 0.08 && l.lights.isEmpty)
            ? min(l.sunElevation, 5)
            : min(l.sunElevation, -5)
        l.sunElevation = (l.sunElevation + rng.signed() * elStep).clamped(to: minElevation...85)
        l.sunSize = (max(l.sunSize, 0.5) * exp(rng.signed() * 0.65 * k)).clamped(to: 0.2...25)
        l.sunBrightness = (l.sunBrightness * exp(rng.signed() * 0.4 * k)).clamped(to: 0.2...10)
        l.skyBrightness = (l.skyBrightness * exp(rng.signed() * 0.45 * k)).clamped(to: 0.0...4)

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
            if l.lights[i].kind == .directional {
                l.lights[i].azimuth += rng.signed() * azStep * 0.8
                l.lights[i].elevation = (l.lights[i].elevation + rng.signed() * elStep * 0.8).clamped(to: -45...85)
            }
            l.lights[i].brightness = (l.lights[i].brightness * exp(rng.signed() * 0.35 * k))
                .clamped(to: 0.05...8)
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

        mutating func int(in range: Range<Int>) -> Int {
            guard !range.isEmpty else { return range.lowerBound }
            return range.lowerBound + Int(next() % UInt64(range.count))
        }
    }
}
