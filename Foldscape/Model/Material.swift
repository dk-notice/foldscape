/// What the surface is made of: its colour, from three sources layered in this order
/// (`surfaceColour()` in Shaders/PathTracer.h), and how it reflects (`roughness`, `metal`):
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

    /// Above 1 a surface would reflect more light than reaches it.
    static let colourRange: ClosedRange<Double> = 0...1
    static let amountRange: ClosedRange<Double> = 0...1
    static let slopeAngleRange: ClosedRange<Double> = 1...90
    static let gradientCountRange: ClosedRange<Int> = 2...5
    /// Above zero: the inspector's Repeat bar is logarithmic (`SliderTravel`).
    static let gradientRepeatRange: ClosedRange<Double> = 0.1...10
    static let gradientOffsetRange: ClosedRange<Double> = 0...1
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
        slopeAmount = try c.decodeIfPresent(Double.self, forKey: .slopeAmount) ?? d.slopeAmount
        slopeAngle = try c.decodeIfPresent(Double.self, forKey: .slopeAngle) ?? d.slopeAngle
        gradientAmount = try c.decodeIfPresent(Double.self, forKey: .gradientAmount) ?? d.gradientAmount
        gradientColours = try c.decodeIfPresent([SIMD3<Double>].self, forKey: .gradientColours) ?? d.gradientColours
        gradientCount = try c.decodeIfPresent(Int.self, forKey: .gradientCount) ?? d.gradientCount
        gradientRepeat = try c.decodeIfPresent(Double.self, forKey: .gradientRepeat) ?? d.gradientRepeat
        gradientOffset = try c.decodeIfPresent(Double.self, forKey: .gradientOffset) ?? d.gradientOffset
        roughness = try c.decodeIfPresent(Double.self, forKey: .roughness) ?? d.roughness
        metal = try c.decodeIfPresent(Double.self, forKey: .metal) ?? d.metal
        glitterSmoothing = try c.decodeIfPresent(Double.self, forKey: .glitterSmoothing) ?? d.glitterSmoothing
        coat = try c.decodeIfPresent(Double.self, forKey: .coat) ?? d.coat
        coatRoughness = try c.decodeIfPresent(Double.self, forKey: .coatRoughness) ?? d.coatRoughness
        finishPerColour = try c.decodeIfPresent(Bool.self, forKey: .finishPerColour) ?? d.finishPerColour
        planeFinishes = try c.decodeIfPresent([Finish].self, forKey: .planeFinishes) ?? d.planeFinishes
        gradientFinishes = try c.decodeIfPresent([Finish].self, forKey: .gradientFinishes) ?? d.gradientFinishes
        topFinish = try c.decodeIfPresent(Finish.self, forKey: .topFinish) ?? d.topFinish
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
        material.foldAmount = foldAmount.clamped(to: Self.amountRange)
        material.foldDetail = foldDetail.clamped(to: Self.amountRange)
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
        return material
    }

    /// A finish list cut or topped up with matte to `count`, each finish clamped.
    private static func padded(_ finishes: [Finish], count: Int) -> [Finish] {
        var list = Array(finishes.prefix(count))
        while list.count < count { list.append(.matte) }
        return list.map { $0.clamped() }
    }

    /// The finishes each color reflects with: its own with `finishPerColour` on, otherwise the
    /// whole surface's. A blend between a scene with per-color finishes and one without uses
    /// these, so the colors of the second keep the look they had.
    var effectivePlaneFinishes: [Finish] {
        finishPerColour ? planeFinishes : Array(repeating: surfaceFinish, count: planeFinishes.count)
    }
    var effectiveGradientFinishes: [Finish] {
        finishPerColour ? gradientFinishes : Array(repeating: surfaceFinish, count: gradientFinishes.count)
    }
    var effectiveTopFinish: Finish { finishPerColour ? topFinish : surfaceFinish }
    /// The gradient's finishes as `count` stops, as `gradientStops` does for its colors: its own
    /// when the count matches, otherwise its ramp sampled at `count` even steps (eased between
    /// stops, as the shader blends them).
    func gradientFinishStops(_ count: Int) -> [Finish] {
        let finishes = effectiveGradientFinishes
        let used = gradientCount.clamped(to: Self.gradientCountRange)
        if count == used { return Array(finishes.prefix(count)) }
        return (0..<count).map { step in
            let x = Double(step) / Double(count) * Double(used)
            let i = Int(x.rounded(.down)) % used, j = (i + 1) % used
            let f = x - x.rounded(.down)
            return Finish.blend(finishes[i], finishes[j], f * f * (3 - 2 * f))
        }
    }

    /// `roughness` and `metal` as one `Finish`.
    var surfaceFinish: Finish { Finish(roughness: roughness, metal: metal) }

    /// A colour list cut or topped up from `defaults` to their length, each colour clamped.
    private static func padded(_ colours: [SIMD3<Double>], from defaults: [SIMD3<Double>]) -> [SIMD3<Double>] {
        var list = Array(colours.prefix(defaults.count))
        while list.count < defaults.count { list.append(defaults[list.count]) }
        return list.map { $0.clampedComponents(to: colourRange) }
    }
}
