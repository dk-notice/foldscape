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
    /// first `gradientCount` gradient colors in Gradient.
    func hasShine(planeCount: Int) -> Bool {
        let shines = { (finish: Finish) in finish.roughness < 1 || finish.metal > 0 }
        if coat > 0 || surfaceFinishShows && shines(surfaceFinish) { return true }
        guard finishPerColour else { return false }
        let material = clamped()
        let planes = gradientAmount < 1 ? material.planeFinishes.prefix(planeCount) : []
        let gradient = gradientAmount > 0 ? material.gradientFinishes.prefix(material.gradientCount) : []
        return planes.contains(where: shines) || gradient.contains(where: shines) || slopeAmount > 0 && shines(topFinish)
    }

    /// Whether the whole surface's Roughness and Metal show anywhere: always with per-color
    /// finishes off; with them on, only on the banding (Planes, with Fold color below 1).
    var surfaceFinishShows: Bool {
        !finishPerColour || (gradientAmount < 1 && foldAmount < 1)
    }

    // The Surface tab's two sections (step 34a) each reset their own half of the material.
    // Each half lists its settings, so a new setting left out of both is reset by neither:
    // `EverySettingTests` catches that, and a setting listed in both.

    /// This material with the Finish section's settings at their defaults and the colors kept.
    func withDefaultFinish() -> Material {
        var material = self
        material.takeFinish(from: Material())
        return material
    }

    /// This material with the Color section's settings at their defaults and the finish kept.
    func withDefaultColours() -> Material {
        var material = self
        material.takeColours(from: Material())
        return material
    }

    /// The Finish section's settings: how the surface reflects, for the whole surface and
    /// per color.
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
