import Foundation
import Testing
@testable import Foldscape

/// The Material menu's presets (step 33a): what applying one changes and keeps, undo, and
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

    /// A finish changes only how the surface reflects; every color and coloring setting stays,
    /// while finish drivers turn off so the preset's Roughness, Metal and Coat take effect.
    @Test(arguments: MaterialPreset.finishes)
    func aFinishKeepsTheColors(_ preset: MaterialPreset) {
        var before = SceneModelTests.edited.material
        before.glitterSmoothing = 0.3
        before.roughnessDriver.source = .curvature
        let after = before.applying(preset)
        #expect(after.roughness == preset.roughness && after.metal == preset.metal)
        #expect(after.coat == preset.coat && after.coatRoughness == preset.coatRoughness)
        #expect(after.transmission == preset.transmission && after.subsurface == preset.subsurface)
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

    /// Half-way in the mixer from a matte default to gold lacquer, every number of the material is half-way.
    @Test func theMixerBlendsTwoPresets() {
        let a = SceneModel()
        var b = SceneModel()
        b.material = b.material.applying(.gold).applying(.lacquer)
        let mixed = MixerTests.mixer(towards: b, 0.5).applied(to: a).material
        #expect(mixed.roughness == 0.75 && mixed.metal == 0 && mixed.coat == 0.5)
        #expect(isClose(mixed.gradientColours[0], Blend.vector(a.material.gradientColours[0], b.material.gradientColours[0], 0.5), within: 1e-6))
    }

    @Test(arguments: MaterialPreset.quickChips)
    func matchesDetectsAppliedQuickChipsAndRejectsEdits(_ preset: MaterialPreset) {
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
