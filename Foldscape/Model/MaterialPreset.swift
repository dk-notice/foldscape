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

    // Metals. Their colors are measured reflectances of the pure metals seen head on, which
    // are linear already (the table in Real-Time Rendering, 4th edition, Table 9.2), so they
    // are written as linear, not as screen colors like the other defaults.
    static let gold = MaterialPreset(name: "Gold", roughness: 0.2, metal: 1, colour: [1.00, 0.71, 0.29])
    static let copper = MaterialPreset(name: "Copper", roughness: 0.25, metal: 1, colour: [0.95, 0.64, 0.54])
    static let brushedSteel = MaterialPreset(name: "Brushed Steel", roughness: 0.45, metal: 1, colour: [0.56, 0.57, 0.58])

    /// The menu's two groups, in order.
    static let finishes = [chalk, satin, polishedStone, glazedCeramic, lacquer, brushedMetal, polishedMetal, carPaint]
    static let metals = [gold, copper, brushedSteel]
    static let all = finishes + metals
}

nonisolated extension Material {
    /// This material with `preset`'s values written in (see `MaterialPreset`).
    func applying(_ preset: MaterialPreset) -> Material {
        var material = self
        material.roughness = preset.roughness
        material.metal = preset.metal
        material.coat = preset.coat
        material.coatRoughness = preset.coatRoughness
        if let colour = preset.colour {
            material.gradientAmount = 0
            material.foldAmount = 0
            material.slopeAmount = 0
            material.light = colour
            material.dark = colour * 0.7
        }
        return material
    }
}
