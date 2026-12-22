import simd

/// What the surface is made of: how it reflects (`roughness`, `metal`, the clear coat, and
/// decoupled structural drivers for Roughness, Metal, Coat, and Emission), and its colour: a
/// gradient ramp of `gradientColours` driven by a structural signal (`gradientSource`), with an
/// optional `top` colour blended onto upward-facing surfaces (moss, dust, snow) and an optional
/// `cutFace` override on Cutout cross-sections (`surfaceColour()` in `Shaders/PathTracer.h`).
///
/// Colours are linear reflectance, 0…1: the share of light a surface reflects. The defaults
/// are written as screen colours and converted (`ScreenColour`), so they show as written.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Material: Codable, Equatable {
    /// What structural signal from the formula or surface drives the gradient ramp (steps 50, 64a).
    enum GradientSource: String, Codable, Equatable, CaseIterable {
        /// Weighted average distance from the origin across iterations (the original default).
        case orbit
        /// Cavity-to-tip from the orbit trap: deep hollows at one end, outer tips at the other.
        case cavity
        /// Proximity to symmetry fold planes across iterations: crisp veins along creases.
        case crease
        /// Object-space SDF mean curvature: concave crevices → flat → convex worn edges.
        case curvature
        /// Fresnel grazing angle (`1 − |N·V|`) for iridescent rims.
        case rim
        /// 3D geological height layers in fractal space with a gentle 3D noise warp.
        case strata
        /// Distance from the fractal's center out to its outer tips.
        case radial
        /// 3D procedural mineral marbling / speckle in fractal space.
        case veining

        var name: String {
            switch self {
            case .orbit: "Orbit"
            case .cavity: "Cavity"
            case .crease: "Creases"
            case .curvature: "Curvature"
            case .rim: "Rim"
            case .strata: "Strata"
            case .radial: "Radial"
            case .veining: "Veining"
            }
        }
    }

    /// A crossfade towards a second gradient source during a Mixer or Timeline blend (step 50),
    /// matching `ShapeMorph`: `amount` in 0…1 is the share of `source`, the rest is `gradientSource`.
    nonisolated struct GradientSourceMorph: Codable, Equatable {
        var source: GradientSource
        var amount: Double
    }

    var top = ScreenColour.linear([0.80, 0.77, 0.71])
    /// How much of `top` covers fully up-facing surfaces.
    var slopeAmount = 0.45
    /// The tilt from straight up, in degrees, where the top colour starts to appear.
    var slopeAngle = 60.0
    /// The gradient's colours in order; the ramp loops from the last back to the first in Wrap
    /// mode or runs end-to-end in Clamp mode. Always `gradientColourCount` long; only the first
    /// `gradientCount` are used.
    var gradientColours = Material.defaultGradientColours
    var gradientCount = 5
    /// How many times the ramp repeats per unit of the driver value: more gives narrower bands.
    var gradientRepeat = 1.0
    /// Slides the colours along the bands; 1 is a whole loop, so 0 and 1 look the same.
    var gradientOffset = 0.0
    /// Which structural value drives the gradient: orbit average (default), cavity-to-tip,
    /// fold-plane creases, curvature, Fresnel rim, strata, radial, or veining.
    var gradientSource = GradientSource.orbit
    /// Set only while a blend (or Keep Mix) sits part-way between two different gradient sources.
    var gradientSourceMorph: GradientSourceMorph? = nil
    /// False (default): Wrap mode, looping from the last stop back to the first (`Repeat` & `Offset`).
    /// True: Clamp mode, mapping `[gradientMin, gradientMax]` across the stops without looping.
    var gradientClamp = false
    /// Lower driver bound in Clamp mode (values at or below hold the first stop).
    var gradientMin = 0.0
    /// Upper driver bound in Clamp mode (values at or above hold the last stop).
    var gradientMax = 1.0
    /// 1: matte, like chalk (light scatters evenly). Lower: a shine over the colour, sharper
    /// towards 0 (polished). The shader squares it (GGX's α), which makes equal steps look equal.
    var roughness = 1.0
    /// 0: stone, plastic, paint: a colourless shine over the surface colour. 1: metal: no
    /// colour underneath, and the reflection itself takes the surface colour (gold, copper).
    var metal = 0.0
    /// How much the sun's and the lights' highlights are widened where the surface bends within
    /// one pixel (step 31c). 0: not at all. Higher: calmer, a little darker and softer.
    /// Does nothing on a matte surface without a coat.
    var glitterSmoothing = 0.0
    /// A clear glossy layer over the surface (step 32), like lacquer, glaze or a film of water.
    var coat = 0.0
    /// How sharp the coat's reflections are: 0 polished … 1 dull.
    var coatRoughness = Material.defaultCoatRoughness
    /// Emission brightness for gradient stop `i` (step 50); always `gradientColourCount` long.
    var gradientEmissions = Array(repeating: 0.0, count: Material.gradientColourCount)
    /// Optional material override on the exposed Cutout cross-section (step 64b).
    var cutFace = CutFace()
    /// Decoupled structural drivers for Roughness, Metal, Coat, and Emission (step 64b).
    var roughnessDriver = MaterialDriver.defaultRoughness
    var metalDriver = MaterialDriver.defaultMetal
    var coatDriver = MaterialDriver.defaultCoat
    var emissionDriver = MaterialDriver.defaultEmission
    /// Linear emission tint for `emissionDriver`, so dark rock can glow with any color in crevices.
    var emissionDriverColour = ScreenColour.linear([1.0, 0.72, 0.32])

    /// Above 1 a surface would reflect more light than reaches it.
    static let colourRange: ClosedRange<Double> = 0...1
    static let amountRange: ClosedRange<Double> = 0...1
    static let emissionRange: ClosedRange<Double> = 0...100
    static let slopeAngleRange: ClosedRange<Double> = 1...90
    static let gradientCountRange: ClosedRange<Int> = 2...5
    /// Above zero: the inspector's Repeat bar is logarithmic (`SliderTravel`).
    static let gradientRepeatRange: ClosedRange<Double> = 0.1...10
    static let gradientOffsetRange: ClosedRange<Double> = 0...1
    static let gradientBoundRange: ClosedRange<Double> = -2...4
    /// Room for the most colours a gradient can use (`MaxGradientColours`; a test checks).
    static let gradientColourCount = 5

    /// Earth tones (screen colours) used by the Earth gradient set.
    static let earthTones: [SIMD3<Double>] = [
        [0.70, 0.25, 0.14], [0.85, 0.60, 0.20], [0.35, 0.50, 0.25], [0.25, 0.38, 0.58],
        [0.90, 0.82, 0.62], [0.55, 0.18, 0.10], [0.55, 0.52, 0.30],
    ]

    /// Nearly polished, like fresh lacquer (chosen from `MaterialSheets.coatRoughness`, step 32).
    static let defaultCoatRoughness = 0.1

    /// Deep Pastels (step 17b), at Repeat 1 on the default shape: blue-violet faces, green rims and
    /// rose centres in the hollows.
    static let defaultGradientColours = GradientSet.deepPastels.colours
}

// MARK: Loading

nonisolated extension Material {
    /// A field missing from a saved file keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Material()
        top = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .top) ?? d.top
        slopeAmount = try c.decodeIfPresent(Double.self, forKey: .slopeAmount) ?? d.slopeAmount
        slopeAngle = try c.decodeIfPresent(Double.self, forKey: .slopeAngle) ?? d.slopeAngle
        gradientColours = try c.decodeIfPresent([SIMD3<Double>].self, forKey: .gradientColours) ?? d.gradientColours
        gradientCount = try c.decodeIfPresent(Int.self, forKey: .gradientCount) ?? d.gradientCount
        gradientRepeat = try c.decodeIfPresent(Double.self, forKey: .gradientRepeat) ?? d.gradientRepeat
        gradientOffset = try c.decodeIfPresent(Double.self, forKey: .gradientOffset) ?? d.gradientOffset
        if let raw = try c.decodeIfPresent(String.self, forKey: .gradientSource) {
            gradientSource = GradientSource(rawValue: raw) ?? d.gradientSource
        } else {
            gradientSource = d.gradientSource
        }
        gradientSourceMorph = try? c.decodeIfPresent(GradientSourceMorph.self, forKey: .gradientSourceMorph)
        gradientClamp = try c.decodeIfPresent(Bool.self, forKey: .gradientClamp) ?? d.gradientClamp
        gradientMin = try c.decodeIfPresent(Double.self, forKey: .gradientMin) ?? d.gradientMin
        gradientMax = try c.decodeIfPresent(Double.self, forKey: .gradientMax) ?? d.gradientMax
        roughness = try c.decodeIfPresent(Double.self, forKey: .roughness) ?? d.roughness
        metal = try c.decodeIfPresent(Double.self, forKey: .metal) ?? d.metal
        glitterSmoothing = try c.decodeIfPresent(Double.self, forKey: .glitterSmoothing) ?? d.glitterSmoothing
        coat = try c.decodeIfPresent(Double.self, forKey: .coat) ?? d.coat
        coatRoughness = try c.decodeIfPresent(Double.self, forKey: .coatRoughness) ?? d.coatRoughness
        gradientEmissions = try c.decodeIfPresent([Double].self, forKey: .gradientEmissions) ?? d.gradientEmissions
        cutFace = try c.decodeIfPresent(CutFace.self, forKey: .cutFace) ?? d.cutFace
        func driver(_ key: CodingKeys, _ defaults: MaterialDriver) throws -> MaterialDriver {
            guard c.contains(key), try !c.decodeNil(forKey: key) else { return defaults }
            return try MaterialDriver(from: c.superDecoder(forKey: key), defaults: defaults)
        }
        roughnessDriver = try driver(.roughnessDriver, d.roughnessDriver)
        metalDriver = try driver(.metalDriver, d.metalDriver)
        coatDriver = try driver(.coatDriver, d.coatDriver)
        emissionDriver = try driver(.emissionDriver, d.emissionDriver)
        emissionDriverColour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .emissionDriverColour) ?? d.emissionDriverColour
    }

    /// Every value inside what the renderer handles. A gradient colour list of the wrong length is
    /// cut or topped up from the defaults.
    func clamped() -> Material {
        var material = self
        material.top = top.clampedComponents(to: Self.colourRange)
        material.gradientColours = Self.padded(gradientColours, from: Self.defaultGradientColours)
        material.gradientCount = gradientCount.clamped(to: Self.gradientCountRange)
        material.gradientRepeat = gradientRepeat.clamped(to: Self.gradientRepeatRange)
        material.gradientOffset = gradientOffset.clamped(to: Self.gradientOffsetRange)
        material.gradientMin = gradientMin.clamped(to: Self.gradientBoundRange)
        material.gradientMax = gradientMax.clamped(to: Self.gradientBoundRange)
        if let morph = gradientSourceMorph {
            let amount = morph.amount.clamped(to: Self.amountRange)
            if amount <= 0 || morph.source == gradientSource {
                material.gradientSourceMorph = nil
            } else if amount >= 1 {
                material.gradientSource = morph.source
                material.gradientSourceMorph = nil
            } else {
                material.gradientSourceMorph = GradientSourceMorph(source: morph.source, amount: amount)
            }
        }
        material.slopeAmount = slopeAmount.clamped(to: Self.amountRange)
        material.slopeAngle = slopeAngle.clamped(to: Self.slopeAngleRange)
        material.roughness = roughness.clamped(to: Self.amountRange)
        material.metal = metal.clamped(to: Self.amountRange)
        material.glitterSmoothing = glitterSmoothing.clamped(to: Self.amountRange)
        material.coat = coat.clamped(to: Self.amountRange)
        material.coatRoughness = coatRoughness.clamped(to: Self.amountRange)
        material.gradientEmissions = Self.padded(gradientEmissions, count: Self.gradientColourCount)
        material.cutFace = cutFace.clamped()
        material.roughnessDriver = roughnessDriver.clamped(valueRange: Self.amountRange)
        material.metalDriver = metalDriver.clamped(valueRange: Self.amountRange)
        material.coatDriver = coatDriver.clamped(valueRange: Self.amountRange)
        material.emissionDriver = emissionDriver.clamped(valueRange: Self.emissionRange)
        material.emissionDriverColour = emissionDriverColour.clampedComponents(to: Self.colourRange)
        return material
    }

    /// Gradient emissions as `count` stops, resampled with the shader's smoothstep easing when
    /// two blended gradients have different stop counts.
    func gradientEmissionStops(_ count: Int) -> [Double] {
        let emissions = Self.padded(gradientEmissions, count: Self.gradientColourCount)
        let used = gradientCount.clamped(to: Self.gradientCountRange)
        if count == used { return Array(emissions.prefix(count)) }
        if gradientClamp {
            return (0..<count).map { step in
                let w = Double(step) / Double(max(count - 1, 1))
                let x = w * Double(used - 1)
                let i = min(Int(x.rounded(.down)), used - 2), j = i + 1
                let f = (x - Double(i)).clamped(to: 0...1)
                return Blend.value(emissions[i], emissions[j], f * f * (3 - 2 * f))
            }
        }
        return (0..<count).map { step in
            let x = Double(step) / Double(count) * Double(used)
            let i = Int(x.rounded(.down)) % used, j = (i + 1) % used
            let f = x - x.rounded(.down)
            return Blend.value(emissions[i], emissions[j], f * f * (3 - 2 * f))
        }
    }

    /// Weighted gradient source parts (1 when unblended, 2 during a crossfade), summing to 1.
    var gradientSourceParts: [(source: GradientSource, weight: Double)] {
        guard let morph = gradientSourceMorph else { return [(gradientSource, 1)] }
        let amount = morph.amount.clamped(to: Self.amountRange)
        if amount <= 0 || morph.source == gradientSource { return [(gradientSource, 1)] }
        if amount >= 1 { return [(morph.source, 1)] }
        return [(gradientSource, 1 - amount), (morph.source, amount)]
    }

    /// Whether any decoupled material driver is enabled.
    var hasMaterialDrivers: Bool {
        roughnessDriver.isEnabled || metalDriver.isEnabled || coatDriver.isEnabled || emissionDriver.isEnabled
    }

    /// Whether any part of the surface shines or has a coat (Glitter smoothing does something).
    var hasShine: Bool {
        let material = clamped()
        if material.roughness < 1 || material.metal > 0 || material.coat > 0 || material.cutFace.hasShine {
            return true
        }
        if material.roughnessDriver.isEnabled && (material.roughnessDriver.low < 1 || material.roughnessDriver.high < 1) { return true }
        if material.metalDriver.isEnabled && (material.metalDriver.low > 0 || material.metalDriver.high > 0) { return true }
        if material.coatDriver.isEnabled && (material.coatDriver.low > 0 || material.coatDriver.high > 0) { return true }
        return false
    }

    /// Whether Coat roughness has any active coat to affect (whole surface, Coat driver, or Cut Face).
    var coatRoughnessShows: Bool {
        coat > 0
            || (coatDriver.isEnabled && (coatDriver.low > 0 || coatDriver.high > 0))
            || (cutFace.isEnabled && cutFace.amount > 0 && cutFace.coat > 0)
    }

    /// Whether any active gradient stop, cut face, or material driver emits light.
    var hasActiveEmission: Bool {
        let material = clamped()
        let gradientEmits = material.gradientEmissions.prefix(material.gradientCount).contains { $0 > 0 }
        let driverEmits = material.emissionDriver.isEnabled
            && (material.emissionDriver.low > 0 || material.emissionDriver.high > 0)
        return gradientEmits || material.cutFace.hasEmission || driverEmits
    }

    // MARK: Section resets (Color, Finish, Cut Face)

    // The Surface tab's three sections (Color, Finish, Cut Face) each reset their own part of the
    // material. Each part lists its settings, so a new setting left out of all three is reset by
    // none: `EverySettingTests` catches that, and a setting listed in more than one.

    /// This material with the Finish section's settings at their defaults and the rest kept.
    func withDefaultFinish() -> Material {
        var material = self
        material.takeFinish(from: Material())
        return material
    }

    /// This material with the Color section's settings at their defaults and the rest kept.
    func withDefaultColours() -> Material {
        var material = self
        material.takeColours(from: Material())
        return material
    }

    /// This material with the Cut Face section's settings at their defaults and the rest kept.
    func withDefaultCutFace() -> Material {
        var material = self
        material.takeCutFace(from: Material())
        return material
    }

    private mutating func takeFinish(from other: Material) {
        roughness = other.roughness
        metal = other.metal
        glitterSmoothing = other.glitterSmoothing
        coat = other.coat
        coatRoughness = other.coatRoughness
        roughnessDriver = other.roughnessDriver
        metalDriver = other.metalDriver
        coatDriver = other.coatDriver
        emissionDriver = other.emissionDriver
        emissionDriverColour = other.emissionDriverColour
    }

    private mutating func takeCutFace(from other: Material) {
        cutFace = other.cutFace
    }

    private mutating func takeColours(from other: Material) {
        top = other.top
        slopeAmount = other.slopeAmount
        slopeAngle = other.slopeAngle
        gradientColours = other.gradientColours
        gradientEmissions = other.gradientEmissions
        gradientCount = other.gradientCount
        gradientRepeat = other.gradientRepeat
        gradientOffset = other.gradientOffset
        gradientSource = other.gradientSource
        gradientSourceMorph = other.gradientSourceMorph
        gradientClamp = other.gradientClamp
        gradientMin = other.gradientMin
        gradientMax = other.gradientMax
    }

    /// An emission list cut or topped up with 0 to `count`, each value clamped.
    private static func padded(_ emissions: [Double], count: Int) -> [Double] {
        var list = Array(emissions.prefix(count))
        while list.count < count { list.append(0) }
        return list.map { $0.clamped(to: emissionRange) }
    }

    /// A colour list cut or topped up from `defaults` to their length, each colour clamped.
    private static func padded(_ colours: [SIMD3<Double>], from defaults: [SIMD3<Double>]) -> [SIMD3<Double>] {
        var list = Array(colours.prefix(defaults.count))
        while list.count < defaults.count { list.append(defaults[list.count]) }
        return list.map { $0.clampedComponents(to: colourRange) }
    }
}
