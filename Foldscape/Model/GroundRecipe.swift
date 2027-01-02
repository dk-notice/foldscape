import simd

/// A ready-made ground to start from (step 86): the Ground section's chips. Like
/// `MaterialPreset` and `LightingMood`, a recipe writes plain numbers into `Ground` (nothing
/// extra is stored in scene files), so every setting stays editable and blends as before.
///
/// A recipe is what the ground is made of: its color, Roughness, Metal and ripples. Where the
/// ground is and how far it reaches (whether it shows, Height, Shape, Radius, Edge fade) stay
/// as they are, and so do the wind's direction and the water's drift.
nonisolated struct GroundRecipe: Equatable {
    var name: String
    var help: String
    var colour: SIMD3<Double>
    var roughness: Double
    var metal: Double
    /// 0 is flat: the ground's ripple size and pattern are then left alone (they show nowhere).
    var ripples = 0.0
    var rippleSize = Ground().rippleSize
    var ripplePattern = Ground().ripplePattern

    /// Roughness 1 and Metal 0, so the shader runs its matte ground lines.
    static let matteStone = GroundRecipe(
        name: "Matte Stone",
        help: "A plain matte floor in a warm mid grey: catches shadows, reflects nothing.",
        colour: [0.27, 0.25, 0.23], roughness: 1, metal: 0)

    static let obsidian = GroundRecipe(
        name: "Obsidian",
        help: "Near-black polished stone: a faint, slightly soft reflection, strongest from a low camera.",
        colour: [0.02, 0.02, 0.025], roughness: 0.12, metal: 0)

    static let stillWater = GroundRecipe(
        name: "Still Water",
        help: "Dark, perfectly flat water: a clear reflection from a low camera, faint from above.",
        colour: [0.02, 0.04, 0.05], roughness: 0, metal: 0)

    static let rippledWater = GroundRecipe(
        name: "Rippled Water",
        help: "The same dark water in a light breeze: the reflection breaks up and the lights glitter.",
        colour: [0.02, 0.04, 0.05], roughness: 0, metal: 0,
        ripples: 0.1, rippleSize: 0.3, ripplePattern: .choppy)

    static let mirror = GroundRecipe(
        name: "Mirror",
        help: "A light, perfect mirror: the shape stands on its own reflection.",
        colour: [0.8, 0.8, 0.8], roughness: 0, metal: 1)

    /// A dark metal: where Obsidian and the waters (Metal 0) reflect a few percent seen from
    /// above, this reflects its color's share from any angle, and has no matte layer to turn
    /// grey under a strong light. The black acrylic of a museum plinth.
    static let darkMirror = GroundRecipe(
        name: "Dark Mirror",
        help: "Black acrylic: a dim, clear reflection from any angle, and no grey floor under a strong light.",
        colour: [0.18, 0.18, 0.18], roughness: 0.08, metal: 1)

    /// In the order of the chips.
    static let all = [matteStone, obsidian, stillWater, rippledWater, mirror, darkMirror]
}

nonisolated extension Ground {
    /// This ground made of `recipe`; where it is and how far it reaches stay.
    func made(of recipe: GroundRecipe) -> Ground {
        var ground = self
        ground.colour = recipe.colour
        ground.roughness = recipe.roughness
        ground.metal = recipe.metal
        ground.ripples = recipe.ripples
        if recipe.ripples > 0 {
            ground.rippleSize = recipe.rippleSize
            ground.ripplePattern = recipe.ripplePattern
        }
        return ground
    }

    /// Whether this ground still has `recipe`'s values, closely enough to highlight its chip.
    func matches(_ recipe: GroundRecipe) -> Bool {
        guard simd_distance(colour, recipe.colour) < 1e-3,
              abs(roughness - recipe.roughness) < 1e-4,
              abs(metal - recipe.metal) < 1e-4,
              abs(ripples - recipe.ripples) < 1e-4 else { return false }
        return recipe.ripples == 0
            || (abs(rippleSize - recipe.rippleSize) < 1e-4 && ripplePattern == recipe.ripplePattern)
    }
}
