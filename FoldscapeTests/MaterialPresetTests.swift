import Foundation
import Testing
@testable import Foldscape

/// The Material section's presets (step 33a; seven since step 70-2a): what applying one changes and keeps, undo, and
/// blending between two of them in the mixer (the timeline blends through the same
/// `Material.blend`).
@Suite(.tags(.model))
@MainActor
struct MaterialPresetTests {
    @Test(arguments: MaterialPreset.all)
    func valuesAreInRange(_ preset: MaterialPreset) {
        let material = Material().applying(preset)
        #expect(material.clamped() == material)
    }

    @Test func namesAreUnique() {
        #expect(Set(MaterialPreset.all.map(\.name)).count == MaterialPreset.all.count)
    }

    /// A finish changes only how the surface reflects and lets light through; every color and
    /// coloring setting stays, and so does the texture, while finish drivers turn off so the
    /// preset's Roughness, Metal and Coat take effect.
    @Test(arguments: MaterialPreset.finishes)
    func aFinishKeepsTheColors(_ preset: MaterialPreset) {
        var before = SceneModelTests.edited.material
        before.glitterSmoothing = 0.3
        before.roughnessDriver.source = .curvature
        before.bump = 0.6
        before.translucency = 0.3
        before.subsurfaceAnisotropy = 0.6
        let after = before.applying(preset)
        #expect(after.roughness == preset.roughness && after.metal == preset.metal)
        #expect(after.coat == preset.coat && after.coatRoughness == preset.coatRoughness)
        #expect(after.transmission == preset.transmission && after.subsurface == preset.subsurface)
        #expect(after.sheen == preset.sheen && after.translucency == 0)
        // A material that scatters under the surface does it evenly (step 89).
        #expect(preset.subsurface == 0 || after.subsurfaceAnisotropy == 0)
        #expect(after.bump == 0.6)
        #expect(!after.roughnessDriver.isEnabled && !after.metalDriver.isEnabled && !after.coatDriver.isEnabled)
        var reflectionPutBack = after
        reflectionPutBack.roughness = before.roughness
        reflectionPutBack.metal = before.metal
        reflectionPutBack.coat = before.coat
        reflectionPutBack.coatRoughness = before.coatRoughness
        reflectionPutBack.transmission = before.transmission
        reflectionPutBack.ior = before.ior
        reflectionPutBack.absorptionDepth = before.absorptionDepth
        reflectionPutBack.subsurface = before.subsurface
        reflectionPutBack.subsurfaceDepth = before.subsurfaceDepth
        reflectionPutBack.subsurfaceAnisotropy = before.subsurfaceAnisotropy
        reflectionPutBack.sheen = before.sheen
        reflectionPutBack.sheenRoughness = before.sheenRoughness
        reflectionPutBack.sheenColour = before.sheenColour
        reflectionPutBack.translucency = before.translucency
        reflectionPutBack.roughnessDriver.source = before.roughnessDriver.source
        #expect(reflectionPutBack == before)
    }

    /// A metal paints the shape in its own metallic two-stop gradient with no top slope tint.
    @Test(arguments: MaterialPreset.metals)
    func aMetalIsOnePlainColor(_ preset: MaterialPreset) throws {
        let colour = try #require(preset.colour)
        let material = SceneModelTests.edited.material.applying(preset)
        #expect(material.gradientCount == 2 && material.gradientSource == .orbit && material.slopeAmount == 0)
        #expect(material.gradientColours[0] == colour * 0.7 && material.gradientColours[1] == colour)
        #expect(material.metal == 1)
    }

    @Test func applyingAPresetIsOneUndoStep() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        state.addKey()
        state.currentTime = 2
        state.addKey()
        undoManager.removeAllActions()
        state.play()
        #expect(state.isPlaying)
        let before = state.scene.material
        undoManager.asOneEvent {
            state.applyMaterialPreset(.gold)
        }
        #expect(state.isPlaying == false)
        #expect(state.scene.material == Material().applying(.gold))
        #expect(undoManager.undoActionName == "Gold Material")
        undoManager.undo()
        #expect(state.scene.material == before)
        #expect(undoManager.canUndo == false)
    }

    /// Half-way in the mixer from a matte default to coated gold, every number of the material is half-way.
    @Test func theMixerBlendsTwoPresets() {
        let a = SceneModel()
        var b = SceneModel()
        b.material = b.material.applying(.gold).applying(.coatedMetal)
        let mixed = MixerTests.mixer(towards: b, 0.5).applied(to: a).material
        #expect(mixed.roughness == 0.75 && mixed.metal == 0.5 && mixed.coat == 0.5)
        #expect(isClose(mixed.gradientColours[0], Blend.vector(a.material.gradientColours[0], b.material.gradientColours[0], 0.5), within: 1e-6))
    }

    /// Chalk after Velvet is Chalk again: every material writes Sheen, so none leaves the
    /// velvet rim behind, and only Velvet sets the sheen's width and color.
    @Test func velvetIsTheOnlyMaterialWithSheen() {
        let velvet = Material().applying(.velvet)
        #expect(velvet.sheen == 0.48 && velvet.sheenRoughness == 0.29 && velvet.roughness == 0.9)
        // The owner's recipe gave the color as it shows on screen, #FFF1ED.
        #expect(isClose(velvet.sheenColour, ScreenColour.linear([1, 241.0 / 255, 237.0 / 255]), within: 1e-9))
        for preset in MaterialPreset.all where preset != .velvet {
            let after = velvet.applying(preset)
            #expect(after.sheen == 0 && !after.matches(.velvet), "\(preset.name) after Velvet")
            #expect(after.sheenColour == velvet.sheenColour, "\(preset.name) leaves the sheen's color")
        }
        #expect(velvet.applying(.chalk).matches(.chalk))
    }

    @Test(arguments: MaterialPreset.all)
    func matchesDetectsAnAppliedMaterialAndRejectsEdits(_ preset: MaterialPreset) {
        let applied = SceneModelTests.edited.material.applying(preset)
        #expect(applied.matches(preset) == true)

        var driven = applied
        driven.roughnessDriver.source = .curvature
        #expect(driven.matches(preset) == false)

        var roughened = applied
        roughened.roughness = (applied.roughness > 0.5) ? 0.1 : 0.9
        #expect(roughened.matches(preset) == false)
    }
}
