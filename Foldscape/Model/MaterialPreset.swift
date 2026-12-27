import simd

/// A named material (step 33a): the Surface tab's Material menu. Like a `GradientSet`, applying
/// one writes values into the `Material` and files store the values, never the name, so a
/// preset can be changed afterwards and two scenes blend number by number.
///
/// Two kinds:
/// - **Finishes** (`colour` nil) set how the surface reflects (Roughness, Metal, Coat, Coat
///   roughness) and keep the scene's colors.
/// - **Metals** also give the surface a 2-stop `orbit` gradient from `0.7 × colour` to `colour`
///   with `slopeAmount = 0`, because a metal's reflection *is* its color while the darker stop
///   keeps terraces legible.
///
/// Glitter smoothing is left as it is: it is about the picture's size, not the material.
nonisolated struct MaterialPreset: Equatable {
    var name: String
    var roughness: Double
    var metal: Double
    var coat = 0.0
    var coatRoughness = Material.defaultCoatRoughness
    var transmission = 0.0
    var ior = 1.5
    var absorptionDepth = 1.0
    var subsurface = 0.0
    var subsurfaceDepth = 0.15
    /// A metal's color, linear reflectance seen head on; nil for a finish.
    var colour: SIMD3<Double>? = nil

    // Finishes. Values chosen from `MaterialSheets.presets` (step 33a) and step 67b.
    static let chalk = MaterialPreset(name: "Chalk", roughness: 1, metal: 0)
    static let satin = MaterialPreset(name: "Satin", roughness: 0.5, metal: 0)
    static let polishedStone = MaterialPreset(name: "Polished Stone", roughness: 0.2, metal: 0)
    static let glazedCeramic = MaterialPreset(name: "Glazed Ceramic", roughness: 1, metal: 0, coat: 1, coatRoughness: 0.05)
    static let lacquer = MaterialPreset(name: "Lacquer", roughness: 0.5, metal: 0, coat: 1)
    static let brushedMetal = MaterialPreset(name: "Brushed Metal", roughness: 0.45, metal: 1)
    static let polishedMetal = MaterialPreset(name: "Polished Metal", roughness: 0.15, metal: 1)
    static let carPaint = MaterialPreset(name: "Car Paint", roughness: 0.5, metal: 1, coat: 1)
    static let glass = MaterialPreset(name: "Glass", roughness: 0.02, metal: 0, transmission: 1, ior: 1.5, absorptionDepth: 1.5)
    static let frostedGlass = MaterialPreset(name: "Frosted Glass", roughness: 0.25, metal: 0, transmission: 1, ior: 1.5, absorptionDepth: 1.0)
    static let wax = MaterialPreset(name: "Wax", roughness: 0.25, metal: 0, subsurface: 0.85, subsurfaceDepth: 0.2)

    // Metals, colors in linear reflectance (deepened by power curve so bright skies don't wash gold to cream).
    static let gold = MaterialPreset(name: "Gold", roughness: 0.2, metal: 1, colour: [1.000, 0.471, 0.066])
    static let copper = MaterialPreset(name: "Copper", roughness: 0.25, metal: 1, colour: [0.893, 0.375, 0.258])
    static let brushedSteel = MaterialPreset(name: "Brushed Steel", roughness: 0.45, metal: 1, colour: [0.396, 0.407, 0.418])

    /// The menu's two groups, in order.
    static let finishes = [chalk, satin, polishedStone, glazedCeramic, lacquer, brushedMetal, polishedMetal, carPaint, glass, frostedGlass, wax]
    static let metals = [gold, copper, brushedSteel]
    static let all = finishes + metals

    /// Six everyday presets surfaced as one-click quick chips in the Finish section (step 52c).
    static let quickChips: [MaterialPreset] = [chalk, satin, polishedStone, glazedCeramic, gold, copper]

    /// Compact label for the quick-chip grid so all six stay unclipped at minimum inspector width.
    var chipName: String {
        switch name {
        case "Polished Stone": "Stone"
        case "Glazed Ceramic": "Glazed"
        default: name
        }
    }
}

nonisolated extension Material {
    /// This material with `preset`'s values written in (see `MaterialPreset`).
    func applying(_ preset: MaterialPreset) -> Material {
        var material = clamped()
        material.roughness = preset.roughness
        material.metal = preset.metal
        material.coat = preset.coat
        material.coatRoughness = preset.coatRoughness
        material.transmission = preset.transmission
        if preset.transmission > 0 {
            material.ior = preset.ior
            material.absorptionDepth = preset.absorptionDepth
        }
        material.subsurface = preset.subsurface
        if preset.subsurface > 0 {
            material.subsurfaceDepth = preset.subsurfaceDepth
        }
        // A preset is a material for the whole surface: finish drivers go off.
        material.roughnessDriver.source = nil
        material.metalDriver.source = nil
        material.coatDriver.source = nil
        if let colour = preset.colour {
            material.gradientCount = 2
            material.gradientSource = .orbit
            material.gradientSourceMorph = nil
            material.gradientClamp = false
            material.gradientRepeat = 1
            material.gradientOffset = 0
            material.gradientColours[0] = colour * 0.7
            material.gradientColours[1] = colour
            material.gradientPositions = Material.defaultGradientPositions(count: 2, isClamped: false)
            material.gradientMidpoints = Material.defaultGradientMidpoints
            material.gradientCurve = .smooth
            material.gradientEmissions = Array(repeating: 0, count: Material.gradientColourCount)
            material.slopeAmount = 0
        }
        return material
    }

    /// Whether this material matches `preset`'s values closely enough to highlight its quick chip.
    func matches(_ preset: MaterialPreset) -> Bool {
        guard !roughnessDriver.isEnabled,
              !metalDriver.isEnabled,
              !coatDriver.isEnabled,
              abs(roughness - preset.roughness) < 1e-4,
              abs(metal - preset.metal) < 1e-4,
              abs(coat - preset.coat) < 1e-4,
              preset.coat == 0 || abs(coatRoughness - preset.coatRoughness) < 1e-4,
              abs(transmission - preset.transmission) < 1e-4,
              preset.transmission == 0 || (abs(ior - preset.ior) < 1e-4 && abs(absorptionDepth - preset.absorptionDepth) < 1e-4),
              abs(subsurface - preset.subsurface) < 1e-4,
              preset.subsurface == 0 || abs(subsurfaceDepth - preset.subsurfaceDepth) < 1e-4 else {
            return false
        }
        guard let colour = preset.colour else { return true }
        return gradientCount == 2
            && gradientSource == .orbit
            && gradientSourceMorph == nil
            && slopeAmount == 0
            && gradientColours.count >= 2
            && simd_distance(gradientColours[0], colour * 0.7) < 1e-3
            && simd_distance(gradientColours[1], colour) < 1e-3
    }
}
