/// What the surface is made of: how it reflects (`roughness`, `metal`, the clear coat, and
/// optionally a `Finish` per colour, in Finish.swift), and its colour, from three sources layered
/// in this order (`surfaceColour()` in Shaders/PathTracer.h):
/// 1. **Orbit trap:** `dark` to `light`, the reference's sandstone banding.
/// 2. **Fold history:** one colour per fold plane, picked by which planes mirrored the point
///    while the formula ran. `foldAmount` of it is laid over the banding, keeping the
///    banding's light and dark.
/// 3. **Slope:** `top` blended in on surfaces facing up (moss, dust, snow).
///
/// Instead of 1 and 2 the surface can take a **gradient** (step 13b): a looping ramp of
/// `gradientColours` laid along the formula's orbit, so colours run in smooth bands that follow
/// the form. `gradientAmount` picks between the two: 0 the fold colours, 1 the gradient.
///
/// Colours are linear reflectance, 0…1: the share of light a surface reflects. The defaults
/// are written as screen colours and converted (`ScreenColour`), so they show as written; most
/// land between 0.2 and 0.6 reflectance, like real materials (step 13a). The banding started
/// as the reference's albedo() (reference/shadertoy/kifs_pt_bufferA.glsl), whose numbers,
/// used as linear, gave its pale look.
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
        /// Alternate orbit trap: proximity to coordinate planes (crystalline grid veins).
        case planeTrap
        /// Terraced bands by which iteration came closest to the origin.
        case iteration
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
            case .planeTrap: "Plane Trap"
            case .iteration: "Iteration"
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

    var dark = ScreenColour.linear([0.55, 0.36, 0.26])
    var light = ScreenColour.linear([0.82, 0.70, 0.54])
    var top = ScreenColour.linear([0.80, 0.77, 0.71])
    /// Colour `i` belongs to fold plane `i`. Always `planeColourCount` long, whatever the
    /// plane count, so adding and removing planes never loses a colour.
    var planeColours = Material.defaultPlaneColours
    /// 0: plain banding. 1: the plane colours replace the banding's hue entirely, keeping its
    /// light and dark. The default is 1: below it the banding's beige greys every plane colour.
    var foldAmount = 1.0
    /// Which folds choose the colour: 0 mostly the first (big patches), 1 mostly the
    /// last (fine detail), ½ all alike.
    var foldDetail = 0.1
    /// Soft blending between competing fold-plane colours in Planes mode (step 50).
    /// 0: hard winner-take-all edges (exact pre-step-50 behaviour). Higher: feathered seams.
    var foldBlend = 0.0
    /// How much of `top` covers fully up-facing surfaces.
    var slopeAmount = 0.45
    /// The tilt from straight up, in degrees, where the top colour starts to appear.
    var slopeAngle = 60.0
    /// 0: banding and fold colours (the Coloring pop-up's Strongest plane). 1: the gradient (the
    /// default since step 17b).
    /// In between only from a blend (mixer, timeline, Keep Mix): the two looks crossfade.
    var gradientAmount = 1.0
    /// The gradient's colours in order; the ramp loops from the last back to the first. Always
    /// `gradientColourCount` long; only the first `gradientCount` are used.
    var gradientColours = Material.defaultGradientColours
    var gradientCount = 5
    /// How many times the ramp repeats per unit of the orbit value: more gives narrower bands.
    var gradientRepeat = 1.0
    /// Slides the colours along the bands; 1 is a whole loop, so 0 and 1 look the same.
    var gradientOffset = 0.0
    /// Which structural value drives the gradient: orbit average (default), cavity-to-tip,
    /// fold-plane creases, curvature, Fresnel rim, strata, radial, plane trap, iteration, or veining.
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
    /// At 1 with `metal` 0 the shader keeps the matte code it had before step 30a (`hasGloss()`
    /// in Shaders/Gloss.h), so every older picture stays as it was.
    var roughness = 1.0
    /// 0: stone, plastic, paint: a colourless shine over the surface colour. 1: metal: no
    /// colour underneath, and the reflection itself takes the surface colour (gold, copper).
    var metal = 0.0
    /// How much the sun's and the lights' highlights are widened where the surface bends within
    /// one pixel (step 31c). 0: not at all, the picture before 31c: a polished shape with detail
    /// finer than a pixel glitters and settles slowly. Higher: calmer, a little darker and
    /// softer. Does nothing on a matte surface without a coat. The shader's strength is 4 × its square
    /// (`MaterialUniforms.glitterSpread`), so the slider's low end is fine.
    var glitterSmoothing = 0.0
    /// A clear glossy layer over the surface (step 32), like lacquer, glaze or a film of water.
    /// 0: none, the picture before step 32. 1: a full coat: it mirrors 4 % of the light seen
    /// head on and everything at a grazing angle, with no colour of its own, and lets the rest
    /// through to the surface below, which reflects as `roughness` and `metal` say.
    var coat = 0.0
    /// How sharp the coat's reflections are: 0 polished … 1 dull. Its own number, so a sharp
    /// coat can lie over a satin or rough surface. Does nothing while `coat` is 0.
    var coatRoughness = Material.defaultCoatRoughness
    /// A Roughness and Metal for each color (step 33b). Off: `roughness` and `metal` are the
    /// whole surface's, the picture before 33b. On: each plane color, gradient color and the
    /// top color reflects as its own `Finish` says, blended as the colors are; `roughness` and
    /// `metal` are then the banding's, where no plane color covers it (Fold color below 1).
    /// The coat stays one for the whole surface.
    var finishPerColour = false
    /// Finish `i` belongs to plane color `i`; always `planeColourCount` long, as the colors.
    var planeFinishes = Array(repeating: Finish.matte, count: Material.planeColourCount)
    /// Finish `i` belongs to gradient color `i`; always `gradientColourCount` long.
    var gradientFinishes = Array(repeating: Finish.matte, count: Material.gradientColourCount)
    var topFinish = Finish.matte
    /// Emission brightness for plane color `i` (step 50): 0 is non-emissive, > 0 emits real
    /// path-traced light (`planeColours[i] × planeEmissions[i]`). Always `planeColourCount` long.
    var planeEmissions = Array(repeating: 0.0, count: Material.planeColourCount)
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
    /// One per possible fold plane (`MaxPaletteColours` in SharedTypes.h; a test checks).
    static let planeColourCount = 7

    /// Earth tones that sit well with the sandstone: terracotta, ochre, moss, slate,
    /// cream, rust, olive (screen colours). The default plane colours, older files
    /// (`forOlderFiles`) and the Earth gradient set are all built from these exact numbers,
    /// so never change them: saved scenes would open looking different.
    static let earthTones: [SIMD3<Double>] = [
        [0.70, 0.25, 0.14], [0.85, 0.60, 0.20], [0.35, 0.50, 0.25], [0.25, 0.38, 0.58],
        [0.90, 0.82, 0.62], [0.55, 0.18, 0.10], [0.55, 0.52, 0.30],
    ]

    /// Nearly polished, like fresh lacquer (chosen from `MaterialSheets.coatRoughness`, step 32).
    static let defaultCoatRoughness = 0.1

    static let defaultPlaneColours = earthTones.map(ScreenColour.linear)

    /// Deep Pastels (step 17b), at Repeat 1 on the default shape: blue-violet faces, green rims and
    /// rose centres in the hollows (owner chose from a sheet after the gradient size fix).
    static let defaultGradientColours = GradientSet.deepPastels.colours
}

// MARK: Loading

nonisolated extension Material {
    /// What a file that leaves a material setting out meant: the defaults before step 13a (the
    /// reference's sandstone and step 7's plane colours, written straight into linear fields), and
    /// step 13b's gradient switched off.
    static let forOlderFiles = Material(
        dark: [0.55, 0.36, 0.26], light: [0.86, 0.75, 0.61], top: [0.92, 0.89, 0.83],
        planeColours: earthTones,
        foldAmount: 0.8,
        // Step 13b's gradient written out, so a later change to its defaults leaves older files alone.
        gradientAmount: 0,
        gradientColours: earthTones.prefix(5).map(ScreenColour.linear),
        gradientCount: 4, gradientRepeat: 2, gradientOffset: 0)

    /// A field missing from a saved file keeps its old value (`forOlderFiles`), so older files
    /// open as they looked.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Material.forOlderFiles
        dark = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .dark) ?? d.dark
        light = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .light) ?? d.light
        top = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .top) ?? d.top
        planeColours = try c.decodeIfPresent([SIMD3<Double>].self, forKey: .planeColours) ?? d.planeColours
        foldAmount = try c.decodeIfPresent(Double.self, forKey: .foldAmount) ?? d.foldAmount
        foldDetail = try c.decodeIfPresent(Double.self, forKey: .foldDetail) ?? d.foldDetail
        foldBlend = try c.decodeIfPresent(Double.self, forKey: .foldBlend) ?? d.foldBlend
        slopeAmount = try c.decodeIfPresent(Double.self, forKey: .slopeAmount) ?? d.slopeAmount
        slopeAngle = try c.decodeIfPresent(Double.self, forKey: .slopeAngle) ?? d.slopeAngle
        gradientAmount = try c.decodeIfPresent(Double.self, forKey: .gradientAmount) ?? d.gradientAmount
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
        finishPerColour = try c.decodeIfPresent(Bool.self, forKey: .finishPerColour) ?? d.finishPerColour
        planeFinishes = try c.decodeIfPresent([Finish].self, forKey: .planeFinishes) ?? d.planeFinishes
        gradientFinishes = try c.decodeIfPresent([Finish].self, forKey: .gradientFinishes) ?? d.gradientFinishes
        topFinish = try c.decodeIfPresent(Finish.self, forKey: .topFinish) ?? d.topFinish
        planeEmissions = try c.decodeIfPresent([Double].self, forKey: .planeEmissions) ?? d.planeEmissions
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

    /// Every value inside what the renderer handles. A plane or gradient colour list of the
    /// wrong length is cut or topped up from the defaults.
    func clamped() -> Material {
        var material = self
        material.dark = dark.clampedComponents(to: Self.colourRange)
        material.light = light.clampedComponents(to: Self.colourRange)
        material.top = top.clampedComponents(to: Self.colourRange)
        material.planeColours = Self.padded(planeColours, from: Self.defaultPlaneColours)
        material.gradientColours = Self.padded(gradientColours, from: Self.defaultGradientColours)
        material.gradientAmount = gradientAmount.clamped(to: Self.amountRange)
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
        material.foldAmount = foldAmount.clamped(to: Self.amountRange)
        material.foldDetail = foldDetail.clamped(to: Self.amountRange)
        material.foldBlend = foldBlend.clamped(to: Self.amountRange)
        material.slopeAmount = slopeAmount.clamped(to: Self.amountRange)
        material.slopeAngle = slopeAngle.clamped(to: Self.slopeAngleRange)
        material.roughness = roughness.clamped(to: Self.amountRange)
        material.metal = metal.clamped(to: Self.amountRange)
        material.glitterSmoothing = glitterSmoothing.clamped(to: Self.amountRange)
        material.coat = coat.clamped(to: Self.amountRange)
        material.coatRoughness = coatRoughness.clamped(to: Self.amountRange)
        material.planeFinishes = Self.padded(planeFinishes, count: Self.planeColourCount)
        material.gradientFinishes = Self.padded(gradientFinishes, count: Self.gradientColourCount)
        material.topFinish = topFinish.clamped()
        material.planeEmissions = Self.padded(planeEmissions, count: Self.planeColourCount)
        material.gradientEmissions = Self.padded(gradientEmissions, count: Self.gradientColourCount)
        material.cutFace = cutFace.clamped()
        material.roughnessDriver = roughnessDriver.clamped(valueRange: Self.amountRange)
        material.metalDriver = metalDriver.clamped(valueRange: Self.amountRange)
        material.coatDriver = coatDriver.clamped(valueRange: Self.amountRange)
        material.emissionDriver = emissionDriver.clamped(valueRange: Self.emissionRange)
        material.emissionDriverColour = emissionDriverColour.clampedComponents(to: Self.colourRange)
        return material
    }

    /// Plane colour `index` (below `planeColourCount`); the default where the list is short (a
    /// material not yet clamped).
    func planeColour(at index: Int) -> SIMD3<Double> {
        planeColours.indices.contains(index) ? planeColours[index] : Self.defaultPlaneColours[index]
    }

    /// Sets plane colour `index` (below `planeColourCount`), clamped. A short list is topped up from the defaults first, so
    /// the planes before it keep the colours they showed.
    mutating func setPlaneColour(_ colour: SIMD3<Double>, at index: Int) {
        planeColours = Self.padded(planeColours, from: Self.defaultPlaneColours)
        planeColours[index] = colour.clampedComponents(to: Self.colourRange)
    }

    /// Plane emission `index` (below `planeColourCount`); 0 where the list is short.
    func planeEmission(at index: Int) -> Double {
        planeEmissions.indices.contains(index) ? planeEmissions[index] : 0
    }

    /// Sets plane emission `index` (below `planeColourCount`), clamped.
    mutating func setPlaneEmission(_ emission: Double, at index: Int) {
        planeEmissions = Self.padded(planeEmissions, count: Self.planeColourCount)
        planeEmissions[index] = emission.clamped(to: Self.emissionRange)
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

    /// This material with its per-plane lists (colors, emissions, finishes) in the order `planes`
    /// show them, for the shader, which picks a plane's color by the plane's place in the list.
    /// The same material when no plane has a color slot of its own (`FoldPlane.colourSlot`).
    func withPlaneLists(orderedFor planes: [FoldPlane]) -> Material {
        guard planes.contains(where: { $0.colourSlot != nil }) else { return self }
        let source = clamped()
        var material = source
        for (index, plane) in planes.prefix(Self.planeColourCount).enumerated() {
            guard let slot = plane.colourSlot, source.planeColours.indices.contains(slot) else { continue }
            material.planeColours[index] = source.planeColours[slot]
            material.planeEmissions[index] = source.planeEmissions[slot]
            material.planeFinishes[index] = source.planeFinishes[slot]
        }
        return material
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

    /// Whether any active colour, cut face, or material driver emits light.
    var hasActiveEmission: Bool {
        let material = clamped()
        let planesEmit = material.gradientAmount < 1 && material.foldAmount > 0
            && material.planeEmissions.contains { $0 > 0 }
        let gradientEmits = material.gradientAmount > 0
            && material.gradientEmissions.prefix(material.gradientCount).contains { $0 > 0 }
        let driverEmits = material.emissionDriver.isEnabled && material.emissionDriver.amount > 0
            && (material.emissionDriver.low > 0 || material.emissionDriver.high > 0)
        return planesEmit || gradientEmits || material.cutFace.hasEmission || driverEmits
    }

    /// An emission list cut or topped up with 0 to `count`, each value clamped.
    private static func padded(_ emissions: [Double], count: Int) -> [Double] {
        var list = Array(emissions.prefix(count))
        while list.count < count { list.append(0) }
        return list.map { $0.clamped(to: emissionRange) }
    }

    /// A finish list cut or topped up with matte to `count`, each finish clamped.
    private static func padded(_ finishes: [Finish], count: Int) -> [Finish] {
        var list = Array(finishes.prefix(count))
        while list.count < count { list.append(.matte) }
        return list.map { $0.clamped() }
    }

    /// A colour list cut or topped up from `defaults` to their length, each colour clamped.
    private static func padded(_ colours: [SIMD3<Double>], from defaults: [SIMD3<Double>]) -> [SIMD3<Double>] {
        var list = Array(colours.prefix(defaults.count))
        while list.count < defaults.count { list.append(defaults[list.count]) }
        return list.map { $0.clampedComponents(to: colourRange) }
    }
}

nonisolated extension SceneModel {
    /// The same picture with the material's per-plane lists written in the planes' own order and no
    /// color slots left. For a blend that becomes a scene to edit (Keep Mix): the inspector's
    /// swatch `i` edits color `i`, which must be the one plane `i` shows.
    func withPlaneListsSettled() -> SceneModel {
        var scene = self
        scene.material = material.withPlaneLists(orderedFor: fractal.planes)
        for index in scene.fractal.planes.indices { scene.fractal.planes[index].colourSlot = nil }
        return scene
    }
}
