import Foundation
import Testing
import simd
@testable import Foldscape

/// Step 86: the Ground section's recipes (`GroundRecipe`): what one changes and keeps, and
/// which chip shows selected.
@Suite(.tags(.model))
nonisolated struct GroundRecipeTests {
    /// A ground with nothing at its default, so a value a recipe wrongly reset would show.
    static let edited = Ground(isShown: true, height: -1.5, colour: [0.6, 0.4, 0.2], roughness: 0.4, metal: 0.3,
                               shape: .disc, radius: 4, edgeFade: 0.35, amount: 0.6, ripples: 0.2, rippleSize: 1.5,
                               ripplePattern: .rings, rippleAngle: 40, ripplePhase: 2)

    @Test func thereAreSixWithNamesOfTheirOwn() {
        #expect(GroundRecipe.all.map(\.name) == ["Matte Stone", "Obsidian", "Still Water", "Rippled Water", "Mirror", "Dark Mirror"])
    }

    @Test(arguments: GroundRecipe.all)
    func valuesAreInRange(_ recipe: GroundRecipe) {
        let ground = Ground().made(of: recipe)
        #expect(ground.clamped() == ground)
    }

    /// A recipe is what the ground is made of: where it is, its shape, its edge, a dissolve
    /// under way, and the wind's direction and drift all stay.
    @Test(arguments: GroundRecipe.all)
    func aRecipeKeepsWhereTheGroundIs(_ recipe: GroundRecipe) {
        let made = Self.edited.made(of: recipe)
        #expect(made.colour == recipe.colour && made.roughness == recipe.roughness && made.metal == recipe.metal)
        #expect(made.ripples == recipe.ripples)
        var putBack = made
        putBack.colour = Self.edited.colour
        putBack.roughness = Self.edited.roughness
        putBack.metal = Self.edited.metal
        putBack.ripples = Self.edited.ripples
        if recipe.ripples > 0 {
            #expect(made.rippleSize == recipe.rippleSize && made.ripplePattern == recipe.ripplePattern)
            putBack.rippleSize = Self.edited.rippleSize
            putBack.ripplePattern = Self.edited.ripplePattern
        }
        // A flat recipe leaves the ripples' size and pattern too: they show nowhere.
        #expect(putBack == Self.edited)
    }

    /// Each made ground selects its own chip and no other; one value changed selects none.
    @Test(arguments: GroundRecipe.all)
    func onlyItsOwnChipIsSelected(_ recipe: GroundRecipe) {
        let made = Self.edited.made(of: recipe)
        #expect(GroundRecipe.all.filter { made.matches($0) } == [recipe])
        var rougher = made
        rougher.roughness = recipe.roughness > 0.5 ? 0.3 : 0.6
        #expect(GroundRecipe.all.allSatisfy { !rougher.matches($0) })
        // Moving or reshaping the ground is not a change of what it is made of.
        var moved = made
        moved.height = 3
        moved.shape = .endless
        moved.edgeFade = 0.9
        #expect(moved.matches(recipe))
    }

    /// Matte Stone runs the shader's matte ground lines; the other five its shine.
    @Test func onlyMatteStoneIsMatte() {
        var whole = Self.edited
        whole.amount = 1
        let modes = GroundRecipe.all.map { GroundUniforms(whole.made(of: $0), placement: Placement()).mode }
        #expect(modes == [.matte, .shiny, .shiny, .shiny, .shiny, .shiny])
    }

    /// The untouched ground (Show ground's mid grey) is no recipe's: no chip starts selected.
    @Test func aNewGroundSelectsNoChip() {
        #expect(GroundRecipe.all.allSatisfy { !Ground().matches($0) })
    }
}
