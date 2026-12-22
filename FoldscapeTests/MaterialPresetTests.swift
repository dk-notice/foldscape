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

    /// A preset ends a driver fade a kept blend left part-way, so a driver switched on afterwards
    /// is fully on (no control shows the fade).
    @Test func aPresetEndsADriverFade() throws {
        var material = Material()
        material.roughnessDriver.source = .cavity
        material.roughnessDriver.amount = 0.5
        material.metalDriver.amount = 0.25
        material.coatDriver.amount = 0.75
        let applied = material.applying(try #require(MaterialPreset.all.first))
        #expect(applied.roughnessDriver.amount == 1 && applied.metalDriver.amount == 1 && applied.coatDriver.amount == 1)
    }

    @Test func namesAreUnique() {
        #expect(Set(MaterialPreset.all.map(\.name)).count == MaterialPreset.all.count)
    }

    /// A finish changes only how the surface reflects; every color and coloring setting stays.
    /// It switches per-color finishes off (step 33b) and leaves their values.
    @Test(arguments: MaterialPreset.finishes)
    func aFinishKeepsTheColors(_ preset: MaterialPreset) {
        var before = SceneModelTests.edited.material
        before.glitterSmoothing = 0.3
        before = before.withFinishPerColour(true)
        before.planeFinishes[1] = Finish(roughness: 0.2, metal: 1)
        let after = before.applying(preset)
        #expect(after.roughness == preset.roughness && after.metal == preset.metal)
        #expect(after.coat == preset.coat && after.coatRoughness == preset.coatRoughness)
        #expect(after.finishPerColour == false)
        var reflectionPutBack = after
        reflectionPutBack.roughness = before.roughness
        reflectionPutBack.metal = before.metal
        reflectionPutBack.coat = before.coat
        reflectionPutBack.coatRoughness = before.coatRoughness
        reflectionPutBack.finishPerColour = before.finishPerColour
        #expect(reflectionPutBack == before)
    }

    /// A metal makes the whole surface its one color: plain banding of that color, no fold
    /// colors, no top color.
    @Test(arguments: MaterialPreset.metals)
    func aMetalIsOnePlainColor(_ preset: MaterialPreset) throws {
        let colour = try #require(preset.colour)
        let material = SceneModelTests.edited.material.applying(preset)
        #expect(material.gradientAmount == 0 && material.foldAmount == 0 && material.slopeAmount == 0)
        #expect(material.light == colour && material.dark == colour * 0.7)
        #expect(material.metal == 1)
    }

    @Test func applyingAPresetIsOneUndoStep() {
        let state = AppState.forTests()
        let undoManager = UndoManager.groupedByHand()
        state.undoManager = undoManager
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
        #expect(mixed.gradientAmount == 0.5)
        #expect(isClose(mixed.light, (a.material.light + b.material.light) / 2))
    }

    @Test(arguments: MaterialPreset.quickChips)
    func matchesDetectsAppliedQuickChipsAndRejectsEdits(_ preset: MaterialPreset) {
        let applied = SceneModelTests.edited.material.applying(preset)
        #expect(applied.matches(preset) == true)
        #expect(applied.withFinishPerColour(true).matches(preset) == false)

        var roughened = applied
        roughened.roughness = (applied.roughness > 0.5) ? 0.1 : 0.9
        #expect(roughened.matches(preset) == false)
    }
}
