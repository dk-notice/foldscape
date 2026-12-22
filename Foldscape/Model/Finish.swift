import simd

/// How one part of the surface reflects: the two numbers of the Surface tab's Roughness and
/// Metal, for one color (step 33b). With `Material.finishPerColour` on, each plane color, each
/// gradient color and the top color has its own, so gold veins can run through matte stone.
/// The clear coat stays one for the whole surface: lacquer over an inlay is one layer.
nonisolated struct Finish: Codable, Equatable {
    /// 1 matte … 0 polished, as `Material.roughness`.
    var roughness = 1.0
    /// 0 stone … 1 metal, as `Material.metal`.
    var metal = 0.0

    static let matte = Finish()
}

// MARK: Loading

nonisolated extension Finish {
    /// A field missing from a saved file keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Finish()
        roughness = try c.decodeIfPresent(Double.self, forKey: .roughness) ?? d.roughness
        metal = try c.decodeIfPresent(Double.self, forKey: .metal) ?? d.metal
    }

    func clamped() -> Finish {
        var finish = self
        finish.roughness = roughness.clamped(to: Material.amountRange)
        finish.metal = metal.clamped(to: Material.amountRange)
        return finish
    }
}

// MARK: Per-color finishes on the material

nonisolated extension Material {
    /// `roughness` and `metal` as one `Finish`.
    var surfaceFinish: Finish { Finish(roughness: roughness, metal: metal) }

    /// The finishes each color reflects with: its own with `finishPerColour` on, otherwise the
    /// whole surface's. A blend between a scene with per-color finishes and one without uses
    /// these, so the colors of the second keep the look they had.
    var effectivePlaneFinishes: [Finish] {
        finishPerColour ? planeFinishes : Array(repeating: surfaceFinish, count: planeFinishes.count)
    }
    private var effectiveGradientFinishes: [Finish] {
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
        if gradientClamp {
            return (0..<count).map { step in
                let w = Double(step) / Double(max(count - 1, 1))
                let x = w * Double(used - 1)
                let i = min(Int(x.rounded(.down)), used - 2), j = i + 1
                let f = (x - Double(i)).clamped(to: 0...1)
                return Finish.blend(finishes[i], finishes[j], f * f * (3 - 2 * f))
            }
        }
        return (0..<count).map { step in
            let x = Double(step) / Double(count) * Double(used)
            let i = Int(x.rounded(.down)) % used, j = (i + 1) % used
            let f = x - x.rounded(.down)
            return Finish.blend(finishes[i], finishes[j], f * f * (3 - 2 * f))
        }
    }

    /// This material with per-color finishes switched on or off. Turning them on starts every
    /// color at the whole surface's Roughness and Metal, so the picture doesn't change until a
    /// color is edited.
    func withFinishPerColour(_ on: Bool) -> Material {
        var material = clamped()
        if on, !finishPerColour {
            material.planeFinishes = material.planeFinishes.map { _ in surfaceFinish }
            material.gradientFinishes = material.gradientFinishes.map { _ in surfaceFinish }
            material.topFinish = surfaceFinish
        }
        material.finishPerColour = on
        return material
    }

    /// Whether any part of the surface shines or has a coat (Glitter smoothing does something),
    /// counting only the colors in use: the first `planeCount` plane colors in Planes, the
    /// first `gradientCount` gradient colors in Gradient, active material drivers, and Cut Face.
    func hasShine(planeCount: Int) -> Bool {
        let shines = { (finish: Finish) in finish.roughness < 1 || finish.metal > 0 }
        let material = clamped()
        if material.coat > 0 || material.cutFace.hasShine { return true }
        if material.roughnessDriver.isEnabled && (material.roughnessDriver.low < 1 || material.roughnessDriver.high < 1) { return true }
        if material.metalDriver.isEnabled && (material.metalDriver.low > 0 || material.metalDriver.high > 0) { return true }
        if material.coatDriver.isEnabled && (material.coatDriver.low > 0 || material.coatDriver.high > 0) { return true }
        if material.surfaceFinishShows && shines(material.surfaceFinish) { return true }
        guard material.finishPerColour else { return false }
        let planes = material.gradientAmount < 1 ? material.planeFinishes.prefix(planeCount) : []
        let gradient = material.gradientAmount > 0 ? material.gradientFinishes.prefix(material.gradientCount) : []
        return planes.contains(where: shines) || gradient.contains(where: shines) || material.slopeAmount > 0 && shines(material.topFinish)
    }

    /// Whether the whole surface's Roughness and Metal show anywhere: always with per-color
    /// finishes off; with them on, only on the banding (Planes, with Fold color below 1).
    var surfaceFinishShows: Bool {
        !finishPerColour || (gradientAmount < 1 && foldAmount < 1)
    }

    /// Whether Coat roughness has any active coat to affect (whole surface, Coat driver, or Cut Face).
    var coatRoughnessShows: Bool {
        coat > 0
            || (coatDriver.isEnabled && (coatDriver.low > 0 || coatDriver.high > 0))
            || (cutFace.isEnabled && cutFace.amount > 0 && cutFace.coat > 0)
    }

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

    /// The Finish section's settings: how the surface reflects, for the whole surface,
    /// per color, and decoupled material drivers.
    private mutating func takeFinish(from other: Material) {
        roughness = other.roughness
        metal = other.metal
        glitterSmoothing = other.glitterSmoothing
        coat = other.coat
        coatRoughness = other.coatRoughness
        finishPerColour = other.finishPerColour
        planeFinishes = other.planeFinishes
        gradientFinishes = other.gradientFinishes
        topFinish = other.topFinish
        roughnessDriver = other.roughnessDriver
        metalDriver = other.metalDriver
        coatDriver = other.coatDriver
        emissionDriver = other.emissionDriver
        emissionDriverColour = other.emissionDriverColour
    }

    /// The Cut Face section's settings.
    private mutating func takeCutFace(from other: Material) {
        cutFace = other.cutFace
    }

    /// The Color section's settings: the coloring, its colors and amounts, and the top color.
    private mutating func takeColours(from other: Material) {
        dark = other.dark
        light = other.light
        top = other.top
        planeColours = other.planeColours
        planeEmissions = other.planeEmissions
        foldAmount = other.foldAmount
        foldDetail = other.foldDetail
        foldBlend = other.foldBlend
        slopeAmount = other.slopeAmount
        slopeAngle = other.slopeAngle
        gradientAmount = other.gradientAmount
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
}
