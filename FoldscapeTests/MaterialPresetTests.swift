import Foundation
import Testing
@testable import Foldscape

/// The Material menu's presets (step 33a): what applying one changes and keeps, undo, and
/// blending between two of them in the mixer (the timeline blends through the same
/// `Material.blend`).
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

    /// A finish changes only how the surface reflects; every color and coloring setting stays.
    @Test(arguments: MaterialPreset.finishes)
    func aFinishKeepsTheColors(_ preset: MaterialPreset) {
        var before = SceneModelTests.edited.material
        before.glitterSmoothing = 0.3
        let after = before.applying(preset)
        #expect(after.roughness == preset.roughness && after.metal == preset.metal)
        #expect(after.coat == preset.coat && after.coatRoughness == preset.coatRoughness)
        var reflectionPutBack = after
        reflectionPutBack.roughness = before.roughness
        reflectionPutBack.metal = before.metal
        reflectionPutBack.coat = before.coat
        reflectionPutBack.coatRoughness = before.coatRoughness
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
        let state = AppState(presetLibrary: .noPresets)
        let undoManager = UndoManager.groupedByHand()
        state.undoManager = undoManager
        let before = state.scene.material
        undoManager.asOneEvent {
            state.set(\.material, to: state.scene.material.applying(.gold), actionName: "Gold Material")
        }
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
}
