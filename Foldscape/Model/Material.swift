import simd

/// What the surface is made of: how it reflects (`roughness`, `metal`, the clear coat, the
/// accent finish of a `MaterialMask`, and decoupled structural drivers for Roughness, Metal,
/// Coat, and Emission), and its colour: a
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

    /// Procedural micro-surface bump pattern (step 66b): perturbs the shading normal at the hit
    /// point with zero ray-marching overshoot (`Shaders/PathTracer.h`).
    enum BumpPattern: String, Codable, Equatable, CaseIterable {
        case grain
        case pores
        case strata
        case grooves

        var name: String {
            switch self {
            case .grain: "Grain"
            case .pores: "Pores"
            case .strata: "Strata"
            case .grooves: "Grooves"
            }
        }

        /// The Size a pattern starts at, each chosen where the pattern read best on a polished
        /// cut at 12–16 iterations (the Surface review, "Texture ranges"): a fine hammered
        /// Grain, separate Pores, clear Strata, and Grooves as a soft bevel around openings.
        var startingSize: Double {
            switch self {
            case .grain: 0.025
            case .pores: 0.05
            case .strata: 0.08
            case .grooves: 0.5
            }
        }
    }

    /// How neighboring gradient stops transition into each other (step 70b-1).
    enum GradientCurve: String, Codable, Equatable, CaseIterable {
        /// Soft S-curve easing (smoothstep) between stops; matches Foldscape's original ramp.
        case smooth
        /// Straight Oklab interpolation between stops with no flat shelves at pins.
        case linear
        /// Hard-edged bands: holds stop `i` up to the segment's midpoint, then switches to `i + 1`.
        case step

        var name: String {
            switch self {
            case .smooth: "Smooth"
            case .linear: "Linear"
            case .step: "Step"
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
    /// How much of `top` covers fully up-facing surfaces (0 by default since step 70-1 so a new
    /// scene shows its chosen gradient without an upward tint).
    var slopeAmount = 0.0
    /// The tilt from straight up, in degrees, where the top colour starts to appear.
    var slopeAngle = 60.0
    /// The gradient's colours in order; the ramp loops from the last back to the first in Wrap
    /// mode or runs end-to-end in Clamp mode. Always `gradientColourCount` long; only the first
    /// `gradientCount` are used.
    var gradientColours = Material.defaultGradientColours
    var gradientCount = 5 {
        didSet {
            guard gradientCount != oldValue,
                  hasUniformGradientPositions(count: oldValue, forClamped: gradientClamp) else { return }
            gradientPositions = Self.defaultGradientPositions(count: gradientCount, isClamped: gradientClamp)
        }
    }
    /// Normalized stop positions in `0…1` (always `gradientColourCount` long; active `0..<gradientCount`
    /// stay sorted non-decreasing).
    var gradientPositions = Material.defaultGradientPositions(count: 5, isClamped: false)
    /// Per-segment midpoint bias in `0.05…0.95` (0.5 is even; always `gradientColourCount` long).
    /// Entry `i` governs the transition from stop `i` to stop `(i + 1) % gradientCount`.
    var gradientMidpoints = Material.defaultGradientMidpoints
    /// Transition curve between neighboring stops (`Smooth`, `Linear`, or `Step`).
    var gradientCurve = GradientCurve.smooth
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
    var gradientClamp = false {
        didSet {
            guard gradientClamp != oldValue,
                  hasUniformGradientPositions(count: gradientCount, forClamped: oldValue) else { return }
            gradientPositions = Self.defaultGradientPositions(count: gradientCount, isClamped: gradientClamp)
        }
    }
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
    /// A second finish inside a band of a pattern (step 70e-1).
    var mask = MaterialMask()
    /// Decoupled structural drivers for Roughness, Metal, Coat, and Emission (step 64b). Since
    /// the mask, a Roughness, Metal or Coat driver is that value's "own pattern": while on, it
    /// sets the value everywhere and the mask leaves it alone.
    var roughnessDriver = MaterialDriver.defaultRoughness
    var metalDriver = MaterialDriver.defaultMetal
    var coatDriver = MaterialDriver.defaultCoat
    var emissionDriver = MaterialDriver.defaultEmission
    /// Linear emission tint for `emissionDriver`, so dark rock can glow with any color in crevices.
    var emissionDriverColour = ScreenColour.linear([1.0, 0.72, 0.32])
    /// Procedural micro-surface bump strength (0…2; 0 is off and leaves existing renders
    /// bit-identical, and 0…1 is what it was while 1 was the top, before step 70-2b).
    var bump = 0.0
    /// Micro-surface feature size in fractal space (0.005…2.0; smaller is finer grain).
    var bumpSize = BumpPattern.grain.startingSize
    /// Procedural micro-surface bump pattern (Grain, Pores, Strata, or orbit-trap Grooves).
    var bumpPattern = BumpPattern.grain
    /// Energy-conserving velvet / mineral sheen strength (0…1; 0 is off).
    var sheen = 0.0
    /// Sheen roughness (0…1; lower gives a tighter grazing rim, higher a broader powdery bloom).
    var sheenRoughness = 0.5
    /// Linear tint of the velvet / mineral sheen layer.
    var sheenColour = ScreenColour.linear([0.95, 0.94, 0.92])
    /// Thin-edge translucency backlighting strength (0…1; 0 is off).
    var translucency = 0.0
    /// Thickness reach in fractal units for 2-probe DE backlighting (0.01…1.0).
    var translucencyDepth = 0.15
    /// Linear subsurface tint for thin-edge backlighting.
    var translucencyColour = ScreenColour.linear([1.0, 0.78, 0.52])
    /// Dielectric glass / crystal transmission strength (0…1; 0 is off and leaves existing renders bit-identical).
    var transmission = 0.0
    /// Index of refraction for dielectric glass / crystal (1.0…2.5; 1.5 is glass, 1.33 water, 2.42 diamond).
    var ior = 1.5
    /// Beer–Lambert volumetric absorption distance in fractal units (0.02…5.0; tinted by the surface color).
    var absorptionDepth = 1.0
    /// Multi-bounce volumetric subsurface scattering strength (0…1; 0 is off).
    var subsurface = 0.0
    /// Volumetric scatter mean free path in fractal units (0.01…1.0).
    var subsurfaceDepth = 0.15
    /// Linear subsurface scatter tint for volumetric random-walk SSS.
    var subsurfaceColour = ScreenColour.linear([0.95, 0.72, 0.55])
    /// How strongly light scattered inside the solid keeps its direction (Henyey–Greenstein g;
    /// 0: evenly in every direction, as before step 89). On screen: Subsurface's Directionality.
    var subsurfaceAnisotropy = 0.0

    /// Above 1 a surface would reflect more light than reaches it.
    static let colourRange: ClosedRange<Double> = 0...1
    static let amountRange: ClosedRange<Double> = 0...1
    static let emissionRange: ClosedRange<Double> = 0...100
    /// Micro-bump's Amount alone goes past 1: above it the texture is exaggerated (step 70-2b).
    static let bumpRange: ClosedRange<Double> = 0...2
    static let bumpSizeRange: ClosedRange<Double> = 0.005...2.0
    static let translucencyDepthRange: ClosedRange<Double> = 0.01...1.0
    static let iorRange: ClosedRange<Double> = 1.0...2.5
    static let absorptionDepthRange: ClosedRange<Double> = 0.02...5.0
    static let subsurfaceDepthRange: ClosedRange<Double> = 0.01...1.0
    static let subsurfaceAnisotropyRange: ClosedRange<Double> = 0...0.9
    static let slopeAngleRange: ClosedRange<Double> = 1...90
    static let gradientCountRange: ClosedRange<Int> = 2...8
    static let gradientPositionRange: ClosedRange<Double> = 0...1
    static let gradientMidpointRange: ClosedRange<Double> = 0.05...0.95
    /// Above zero: the inspector's Repeat bar is logarithmic (`SliderTravel`).
    static let gradientRepeatRange: ClosedRange<Double> = 0.1...10
    static let gradientOffsetRange: ClosedRange<Double> = 0...1
    static let gradientBoundRange: ClosedRange<Double> = -2...4
    /// Room for the most colours a gradient can use (`MaxGradientColours`; a test checks).
    static let gradientColourCount = 8

    /// Nearly polished, like fresh lacquer (chosen from `MaterialSheets.coatRoughness`, step 32).
    static let defaultCoatRoughness = 0.1

    /// Deep Pastels (step 17b), at Repeat 1 on the default shape: blue-violet faces, green rims and
    /// rose centres in the hollows. Padded to `gradientColourCount` with 3D-safe tail colours for
    /// slots 6–8 while keeping the 5 default stops exact.
    static let defaultGradientColours: [SIMD3<Double>] = GradientSet.deepPastels.colours + [
        ScreenColour.linear([0.78, 0.75, 0.70]),
        ScreenColour.linear([0.32, 0.44, 0.56]),
        ScreenColour.linear([0.74, 0.46, 0.34]),
    ]

    /// Evenly spaced stop positions for `count` active stops in Wrap (`0, 1/N, …`) or Clamp
    /// (`0, 1/(N−1), …`) mode, padded to `gradientColourCount` with `1.0`.
    static func defaultGradientPositions(count: Int, isClamped: Bool) -> [Double] {
        let used = count.clamped(to: gradientCountRange)
        let divisor = Double(isClamped ? max(used - 1, 1) : used)
        return (0..<gradientColourCount).map { index in
            index < used ? Double(index) / divisor : 1.0
        }
    }

    static let defaultGradientMidpoints = Array(repeating: 0.5, count: gradientColourCount)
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
        if let savedPositions = try c.decodeIfPresent([Double].self, forKey: .gradientPositions) {
            gradientPositions = savedPositions
        } else {
            gradientPositions = Self.defaultGradientPositions(count: gradientCount, isClamped: gradientClamp)
        }
        gradientMidpoints = try c.decodeIfPresent([Double].self, forKey: .gradientMidpoints) ?? d.gradientMidpoints
        if let raw = try c.decodeIfPresent(String.self, forKey: .gradientCurve) {
            gradientCurve = GradientCurve(rawValue: raw) ?? d.gradientCurve
        } else {
            gradientCurve = d.gradientCurve
        }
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
        let savedMask = try c.decodeIfPresent(MaterialMask.self, forKey: .mask)
        mask = savedMask ?? d.mask
        bump = try c.decodeIfPresent(Double.self, forKey: .bump) ?? d.bump
        bumpSize = try c.decodeIfPresent(Double.self, forKey: .bumpSize) ?? d.bumpSize
        if let raw = try c.decodeIfPresent(String.self, forKey: .bumpPattern) {
            bumpPattern = BumpPattern(rawValue: raw) ?? d.bumpPattern
        } else {
            bumpPattern = d.bumpPattern
        }
        sheen = try c.decodeIfPresent(Double.self, forKey: .sheen) ?? d.sheen
        sheenRoughness = try c.decodeIfPresent(Double.self, forKey: .sheenRoughness) ?? d.sheenRoughness
        sheenColour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .sheenColour) ?? d.sheenColour
        translucency = try c.decodeIfPresent(Double.self, forKey: .translucency) ?? d.translucency
        translucencyDepth = try c.decodeIfPresent(Double.self, forKey: .translucencyDepth) ?? d.translucencyDepth
        translucencyColour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .translucencyColour) ?? d.translucencyColour
        transmission = try c.decodeIfPresent(Double.self, forKey: .transmission) ?? d.transmission
        ior = try c.decodeIfPresent(Double.self, forKey: .ior) ?? d.ior
        absorptionDepth = try c.decodeIfPresent(Double.self, forKey: .absorptionDepth) ?? d.absorptionDepth
        subsurface = try c.decodeIfPresent(Double.self, forKey: .subsurface) ?? d.subsurface
        subsurfaceDepth = try c.decodeIfPresent(Double.self, forKey: .subsurfaceDepth) ?? d.subsurfaceDepth
        subsurfaceColour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .subsurfaceColour) ?? d.subsurfaceColour
        subsurfaceAnisotropy = try c.decodeIfPresent(Double.self, forKey: .subsurfaceAnisotropy) ?? d.subsurfaceAnisotropy
        // A file from before the mask: its drivers become one where they can (after every
        // value is read: the accent starts from the base finish and Micro-bump). Not when the
        // file's materials would become masks that don't blend (`SceneFile.contents(from:)`).
        if savedMask == nil, decoder.userInfo[Self.keepsDriversAsSaved] as? Bool != true {
            // Brought inside their ranges first: whether two drivers agree, and where the
            // band lies, is decided on the numbers the scene would have shown.
            roughnessDriver = roughnessDriver.clamped(valueRange: Self.amountRange)
            metalDriver = metalDriver.clamped(valueRange: Self.amountRange)
            coatDriver = coatDriver.clamped(valueRange: Self.amountRange)
            replaceSharedDriversWithMask()
        }
    }

    /// Every value inside what the renderer handles. A gradient colour list of the wrong length is
    /// cut or topped up from the defaults.
    func clamped() -> Material {
        var material = self
        material.top = top.clampedComponents(to: Self.colourRange)
        material.gradientColours = Self.padded(gradientColours, from: Self.defaultGradientColours)
        material.gradientCount = gradientCount.clamped(to: Self.gradientCountRange)
        material.gradientPositions = Self.clampedPositions(
            gradientPositions, count: material.gradientCount, isClamped: material.gradientClamp
        )
        material.gradientMidpoints = Self.paddedMidpoints(gradientMidpoints)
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
        material.gradientEmissions = Self.paddedEmissions(gradientEmissions)
        material.cutFace = cutFace.clamped()
        material.mask = mask.clamped()
        material.roughnessDriver = roughnessDriver.clamped(valueRange: Self.amountRange)
        material.metalDriver = metalDriver.clamped(valueRange: Self.amountRange)
        material.coatDriver = coatDriver.clamped(valueRange: Self.amountRange)
        material.emissionDriver = emissionDriver.clamped(valueRange: Self.emissionRange)
        material.emissionDriverColour = emissionDriverColour.clampedComponents(to: Self.colourRange)
        material.bump = bump.clamped(to: Self.bumpRange)
        material.bumpSize = bumpSize.clamped(to: Self.bumpSizeRange)
        material.sheen = sheen.clamped(to: Self.amountRange)
        material.sheenRoughness = sheenRoughness.clamped(to: Self.amountRange)
        material.sheenColour = sheenColour.clampedComponents(to: Self.colourRange)
        material.translucency = translucency.clamped(to: Self.amountRange)
        material.translucencyDepth = translucencyDepth.clamped(to: Self.translucencyDepthRange)
        material.translucencyColour = translucencyColour.clampedComponents(to: Self.colourRange)
        material.transmission = transmission.clamped(to: Self.amountRange)
        material.ior = ior.clamped(to: Self.iorRange)
        material.absorptionDepth = absorptionDepth.clamped(to: Self.absorptionDepthRange)
        material.subsurface = subsurface.clamped(to: Self.amountRange)
        material.subsurfaceDepth = subsurfaceDepth.clamped(to: Self.subsurfaceDepthRange)
        material.subsurfaceColour = subsurfaceColour.clampedComponents(to: Self.colourRange)
        material.subsurfaceAnisotropy = subsurfaceAnisotropy.clamped(to: Self.subsurfaceAnisotropyRange)
        return material
    }

    /// Whether the active stops sit at the default even spacing for `count` and `isClamped`.
    func hasUniformGradientPositions(count: Int? = nil, forClamped isClamped: Bool) -> Bool {
        let used = (count ?? gradientCount).clamped(to: Self.gradientCountRange)
        let expected = Self.defaultGradientPositions(count: used, isClamped: isClamped)
        guard gradientPositions.count >= used else { return false }
        return (0..<used).allSatisfy { abs(gradientPositions[$0] - expected[$0]) < 1e-5 }
    }

    /// Whether this ramp matches the original evenly spaced, 0.5-midpoint Smooth curve so the
    /// shader and CPU ramp can take the bit-identical fast path.
    var isUniformGradientRamp: Bool {
        guard gradientCurve == .smooth else { return false }
        let used = gradientCount.clamped(to: Self.gradientCountRange)
        guard hasUniformGradientPositions(forClamped: gradientClamp) else { return false }
        let segments = gradientClamp ? max(used - 1, 0) : used
        guard gradientMidpoints.count >= segments else { return false }
        return (0..<segments).allSatisfy { abs(gradientMidpoints[$0] - 0.5) < 1e-5 }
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

    /// Whether the mask gives its band another Roughness, Metal or Coat than the base: a value
    /// with a pattern of its own (its driver) is not the mask's.
    private func maskSets(_ accent: Double, _ driver: MaterialDriver, where differs: (Double) -> Bool) -> Bool {
        mask.isEnabled && !driver.isEnabled && differs(accent)
    }

    /// Whether the mask's band has a Micro-bump amount of its own (the shader then works the
    /// amount out per hit).
    var maskSetsBump: Bool { mask.isEnabled && mask.bump != bump }

    /// Whether any part of the surface shines or has a coat (Glitter smoothing does something).
    var hasShine: Bool {
        let material = clamped()
        if material.roughness < 1 || material.metal > 0 || material.coat > 0 || material.transmission > 0 || material.cutFace.hasShine {
            return true
        }
        if material.roughnessDriver.isEnabled && (material.roughnessDriver.low < 1 || material.roughnessDriver.high < 1) { return true }
        if material.metalDriver.reachesAboveZero { return true }
        if material.coatDriver.reachesAboveZero { return true }
        return material.maskSets(material.mask.roughness, material.roughnessDriver) { $0 < 1 }
            || material.maskSets(material.mask.metal, material.metalDriver) { $0 > 0 }
            || material.maskSets(material.mask.coat, material.coatDriver) { $0 > 0 }
    }

    /// Whether Coat roughness has any active coat to affect (whole surface, the mask's band,
    /// Coat driver, or Cut Face).
    var coatRoughnessShows: Bool {
        coat > 0
            || coatDriver.reachesAboveZero
            || maskSets(mask.coat, coatDriver) { $0 > 0 }
            || (cutFace.isEnabled && cutFace.amount > 0 && cutFace.coat > 0)
    }

    /// Whether any active gradient stop, cut face, or material driver emits light.
    var hasActiveEmission: Bool {
        let material = clamped()
        let gradientEmits = material.gradientEmissions.prefix(material.gradientCount).contains { $0 > 0 }
        return gradientEmits || material.cutFace.hasEmission || material.emissionDriver.reachesAboveZero
    }

    // MARK: Section resets (the Color and Surface tabs' sections)

    // Each section resets only its own part of the material: Palette, Color Mapping, and Upward
    // Tint on the Color tab (together making `withDefaultColours()`), plus Finish, Texture, Light
    // Through, Material Mask, Emission and Cut Face on Surface (step 70-2a split the first
    // five out of one Finish). `EverySettingTests` checks that every setting is reset by exactly
    // one section.

    /// This material with the Finish section's settings (reflections, coat, sheen, glitter
    /// smoothing) at their defaults and the rest kept.
    func withDefaultFinish() -> Material {
        var material = self
        material.takeFinish(from: Material())
        return material
    }

    /// This material with the Texture section's settings (Micro-bump) at their defaults.
    func withDefaultTexture() -> Material {
        var material = self
        let other = Material()
        material.bump = other.bump
        material.bumpSize = other.bumpSize
        material.bumpPattern = other.bumpPattern
        return material
    }

    /// This material with another Micro-bump pattern. A Size still at the old pattern's
    /// starting size moves to the new pattern's; any other Size was chosen and is kept. Nothing
    /// is saved to say which: a Size set by hand to exactly the starting size follows too,
    /// which is what it would have been anyway.
    func withBumpPattern(_ pattern: BumpPattern) -> Material {
        var material = self
        if bumpSize == bumpPattern.startingSize { material.bumpSize = pattern.startingSize }
        material.bumpPattern = pattern
        return material
    }

    /// This material with the Light Through section's settings (Backlight, Glass, Subsurface)
    /// at their defaults.
    func withDefaultLightThrough() -> Material {
        var material = self
        let other = Material()
        material.translucency = other.translucency
        material.translucencyDepth = other.translucencyDepth
        material.translucencyColour = other.translucencyColour
        material.transmission = other.transmission
        material.ior = other.ior
        material.absorptionDepth = other.absorptionDepth
        material.subsurface = other.subsurface
        material.subsurfaceDepth = other.subsurfaceDepth
        material.subsurfaceColour = other.subsurfaceColour
        material.subsurfaceAnisotropy = other.subsurfaceAnisotropy
        return material
    }

    /// This material with the Material Mask section's settings at their defaults: the mask
    /// off, and no Roughness, Metal or Coat pattern of its own.
    func withDefaultMaterialMask() -> Material {
        var material = self
        let other = Material()
        material.mask = other.mask
        material.roughnessDriver = other.roughnessDriver
        material.metalDriver = other.metalDriver
        material.coatDriver = other.coatDriver
        return material
    }

    /// This material with the Emission section's settings (the Emission driver and its glow
    /// color) at their defaults. A gradient stop's own emission is the Palette's.
    func withDefaultEmission() -> Material {
        var material = self
        let other = Material()
        material.emissionDriver = other.emissionDriver
        material.emissionDriverColour = other.emissionDriverColour
        return material
    }

    /// This material with the Palette section's settings (colors, count, stop emissions) at their
    /// defaults and the rest kept.
    func withDefaultPalette() -> Material {
        var material = self
        material.takePalette(from: Material())
        return material
    }

    /// This material with the Color Mapping section's settings (source, wrap/clamp, repeat/offset,
    /// min/max) at their defaults and the rest kept.
    func withDefaultColorMapping() -> Material {
        var material = self
        material.takeColorMapping(from: Material())
        return material
    }

    /// This material with the Upward Tint section's settings (top color, slope amount and angle)
    /// at their defaults and the rest kept.
    func withDefaultUpwardTint() -> Material {
        var material = self
        material.takeUpwardTint(from: Material())
        return material
    }

    /// This material with all Color tab settings at their defaults and the rest kept.
    func withDefaultColours() -> Material {
        var material = self
        material.takeColours(from: Material())
        return material
    }

    /// This material with the Cut Face section's settings at their defaults and the rest kept.
    func withDefaultCutFace() -> Material {
        var material = self
        material.cutFace = Material().cutFace
        return material
    }

    private mutating func takeFinish(from other: Material) {
        roughness = other.roughness
        metal = other.metal
        glitterSmoothing = other.glitterSmoothing
        coat = other.coat
        coatRoughness = other.coatRoughness
        sheen = other.sheen
        sheenRoughness = other.sheenRoughness
        sheenColour = other.sheenColour
    }

    /// Takes `other`'s ramp and stop glow (the Colors scope of Mutate, and a saved palette).
    /// Evenly spaced stops are spaced again for this material's own Wrap or Clamp mode.
    mutating func takePalette(from other: Material) {
        gradientColours = other.gradientColours
        gradientEmissions = other.gradientEmissions
        gradientCount = other.gradientCount
        gradientPositions = other.hasUniformGradientPositions(forClamped: other.gradientClamp)
            ? Self.defaultGradientPositions(count: other.gradientCount, isClamped: gradientClamp)
            : other.gradientPositions
        gradientMidpoints = other.gradientMidpoints
        gradientCurve = other.gradientCurve
    }

    private mutating func takeColorMapping(from other: Material) {
        gradientRepeat = other.gradientRepeat
        gradientOffset = other.gradientOffset
        gradientSource = other.gradientSource
        gradientSourceMorph = other.gradientSourceMorph
        setGradientClamp(other.gradientClamp)
        gradientMin = other.gradientMin
        gradientMax = other.gradientMax
    }

    private mutating func takeUpwardTint(from other: Material) {
        top = other.top
        slopeAmount = other.slopeAmount
        slopeAngle = other.slopeAngle
    }

    private mutating func takeColours(from other: Material) {
        takePalette(from: other)
        takeColorMapping(from: other)
        takeUpwardTint(from: other)
    }

    /// An emission list cut or topped up with 0 to `gradientColourCount`, each value clamped.
    private static func paddedEmissions(_ emissions: [Double]) -> [Double] {
        var list = Array(emissions.prefix(gradientColourCount))
        while list.count < gradientColourCount { list.append(0) }
        return list.map { $0.clamped(to: emissionRange) }
    }

    /// A colour list cut or topped up from `defaults` to their length, each colour clamped.
    private static func padded(_ colours: [SIMD3<Double>], from defaults: [SIMD3<Double>]) -> [SIMD3<Double>] {
        var list = Array(colours.prefix(defaults.count))
        while list.count < defaults.count { list.append(defaults[list.count]) }
        return list.map { $0.clampedComponents(to: colourRange) }
    }

    /// A stop-position list cut or topped up to `gradientColourCount`, clamped to `0…1`, with
    /// active stops `0..<count` kept monotonically non-decreasing.
    private static func clampedPositions(_ positions: [Double], count: Int, isClamped: Bool) -> [Double] {
        let defaults = defaultGradientPositions(count: count, isClamped: isClamped)
        var list = Array(positions.prefix(gradientColourCount))
        while list.count < gradientColourCount { list.append(defaults[list.count]) }
        list = list.map { $0.clamped(to: gradientPositionRange) }
        for index in 1..<count where list[index] < list[index - 1] {
            list[index] = list[index - 1]
        }
        return list
    }

    /// A midpoint list cut or topped up with `0.5` to `gradientColourCount`, each value clamped
    /// to `0.05…0.95`.
    private static func paddedMidpoints(_ midpoints: [Double]) -> [Double] {
        var list = Array(midpoints.prefix(gradientColourCount))
        while list.count < gradientColourCount { list.append(0.5) }
        return list.map { $0.clamped(to: gradientMidpointRange) }
    }
}
