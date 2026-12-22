import simd

/// A named material (step 33a): the Surface tab's Material menu. Like a `GradientSet`, applying
/// one writes values into the `Material` and files store the values, never the name, so a
/// preset can be changed afterwards and two scenes blend number by number.
///
/// Two kinds:
/// - **Finishes** (`colour` nil) set how the surface reflects (Roughness, Metal, Coat, Coat
///   roughness) and keep the scene's colors.
/// - **Metals** also give the surface one plain color, because a metal's reflection *is* its
///   color: gold over a blue-and-green gradient would not read as gold. The coloring becomes
///   Planes with Fold color 0 and Slope amount 0, and the banding runs from 0.7 of the color
///   to the color, so the terraces still show (the recipe of `MaterialSheets.plain`).
///
/// Glitter smoothing is left as it is: it is about the picture's size, not the material.
/// Per-color finishes (step 33b) are switched off: a preset is for the whole surface.
nonisolated struct MaterialPreset: Equatable {
    var name: String
    var roughness: Double
    var metal: Double
    var coat = 0.0
    var coatRoughness = Material.defaultCoatRoughness
    /// A metal's color, linear reflectance seen head on; nil for a finish.
    var colour: SIMD3<Double>? = nil

    // Finishes. Values chosen from `MaterialSheets.presets` (step 33a).
    static let chalk = MaterialPreset(name: "Chalk", roughness: 1, metal: 0)
    static let satin = MaterialPreset(name: "Satin", roughness: 0.5, metal: 0)
    static let polishedStone = MaterialPreset(name: "Polished Stone", roughness: 0.2, metal: 0)
    static let glazedCeramic = MaterialPreset(name: "Glazed Ceramic", roughness: 1, metal: 0, coat: 1, coatRoughness: 0.05)
    static let lacquer = MaterialPreset(name: "Lacquer", roughness: 0.5, metal: 0, coat: 1)
    static let brushedMetal = MaterialPreset(name: "Brushed Metal", roughness: 0.45, metal: 1)
    static let polishedMetal = MaterialPreset(name: "Polished Metal", roughness: 0.15, metal: 1)
    static let carPaint = MaterialPreset(name: "Car Paint", roughness: 0.5, metal: 1, coat: 1)

    // Metals, colors in linear reflectance. They start from the head-on reflectance of each pure
    // metal as commonly quoted for real-time renderers (gold 1.00, 0.71, 0.29; copper 0.95, 0.64,
    // 0.54; iron 0.56, 0.57, 0.58; tables differ in the second decimal, and these were not checked
    // against a primary source), raised to a power to make them deeper:
    // as measured, a bright metal mirroring a bright sky came out pale (gold read as cream)
    // once the tone map had squeezed it. Gold and copper are to the power 2.2, steel to 1.6
    // (chosen from a sheet of 1, 1.6 and 2.2 on a sphere, a rounded cube and the fractal, step 33a).
    static let gold = MaterialPreset(name: "Gold", roughness: 0.2, metal: 1, colour: [1.000, 0.471, 0.066])
    static let copper = MaterialPreset(name: "Copper", roughness: 0.25, metal: 1, colour: [0.893, 0.375, 0.258])
    static let brushedSteel = MaterialPreset(name: "Brushed Steel", roughness: 0.45, metal: 1, colour: [0.396, 0.407, 0.418])

    /// The menu's two groups, in order.
    static let finishes = [chalk, satin, polishedStone, glazedCeramic, lacquer, brushedMetal, polishedMetal, carPaint]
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
        var material = self
        material.roughness = preset.roughness
        material.metal = preset.metal
        material.coat = preset.coat
        material.coatRoughness = preset.coatRoughness
        // A preset is a material for the whole surface: per-color finishes and finish drivers go off.
        // Turned on again, every color starts from the preset's (`withFinishPerColour`).
        material.finishPerColour = false
        material.roughnessDriver.source = nil
        material.metalDriver.source = nil
        material.coatDriver.source = nil
        // And any fade a kept blend left part-way, so a driver turned on later is fully on.
        material.roughnessDriver.amount = 1
        material.metalDriver.amount = 1
        material.coatDriver.amount = 1
        if let colour = preset.colour {
            material.gradientAmount = 0
            material.foldAmount = 0
            material.slopeAmount = 0
            material.light = colour
            material.dark = colour * 0.7
        }
        return material
    }

    /// Whether this material matches `preset`'s values closely enough to highlight its quick chip.
    func matches(_ preset: MaterialPreset) -> Bool {
        guard !finishPerColour,
              !roughnessDriver.isEnabled,
              !metalDriver.isEnabled,
              !coatDriver.isEnabled,
              abs(roughness - preset.roughness) < 1e-4,
              abs(metal - preset.metal) < 1e-4,
              abs(coat - preset.coat) < 1e-4,
              preset.coat == 0 || abs(coatRoughness - preset.coatRoughness) < 1e-4 else {
            return false
        }
        guard let colour = preset.colour else { return true }
        return gradientAmount == 0
            && foldAmount == 0
            && slopeAmount == 0
            && simd_distance(light, colour) < 1e-3
            && simd_distance(dark, colour * 0.7) < 1e-3
    }
}
