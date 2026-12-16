import Foundation
import simd
import Testing
@testable import Foldscape

/// Scoped scene mutations (`Mutation`) and Variations grid behavior: deterministic per seed,
/// scoped strictly to Shape / Surface / Light (preserving framing and untouched parts), clamped
/// to valid ranges, and undoable in one step.
struct MutationTests {
    @Test func shapeMutationPreservesFramingAndLook() {
        let base = SceneModel()
        for strength in Mutation.Strength.allCases {
            let mutated = Mutation.apply(.shape, strength: strength, to: base, seed: 42)
            #expect(mutated.fractal != base.fractal)
            #expect(mutated.camera == base.camera)
            #expect(mutated.placement == base.placement)
            #expect(mutated.material == base.material)
            #expect(mutated.lighting == base.lighting)
            #expect(mutated.ground == base.ground)
            #expect(mutated.lens == base.lens)
            #expect(mutated.post == base.post)
            #expect(mutated.clamped() == mutated)
        }
    }

    @Test func surfaceMutationOnlyChangesMaterial() {
        let base = SceneModel()
        for strength in Mutation.Strength.allCases {
            let mutated = Mutation.apply(.surface, strength: strength, to: base, seed: 99)
            #expect(mutated.material != base.material)
            #expect(mutated.fractal == base.fractal)
            #expect(mutated.camera == base.camera)
            #expect(mutated.lighting == base.lighting)
            #expect(mutated.ground == base.ground)
            #expect(mutated.lens == base.lens)
            #expect(mutated.post == base.post)
            #expect(mutated.clamped() == mutated)
        }
    }

    @Test func lightMutationOnlyChangesLighting() {
        let base = SceneModel()
        for strength in Mutation.Strength.allCases {
            let mutated = Mutation.apply(.light, strength: strength, to: base, seed: 77)
            #expect(mutated.lighting != base.lighting)
            #expect(mutated.fractal == base.fractal)
            #expect(mutated.material == base.material)
            #expect(mutated.camera == base.camera)
            #expect(mutated.ground == base.ground)
            #expect(mutated.lens == base.lens)
            #expect(mutated.post == base.post)
            #expect(mutated.clamped() == mutated)
        }
    }

    @Test func gentleShapeMutationKeepsCentreInsideWedge() {
        let base = SceneModel()
        for seed: UInt64 in 1...16 {
            let mutated = Mutation.apply(.shape, strength: .gentle, to: base, seed: seed)
            for plane in mutated.fractal.planes {
                #expect(simd_dot(mutated.fractal.centre, plane.normal) - plane.offset >= -1e-6)
            }
        }
    }

    @Test func variationsProducesEightDistinctDeterministicVariants() {
        let base = SceneModel()
        let first = Mutation.variations(of: base, scope: .shape, strength: .gentle, baseSeed: 1234)
        let second = Mutation.variations(of: base, scope: .shape, strength: .gentle, baseSeed: 1234)
        #expect(first.count == 8)
        #expect(first == second)
        for i in 0..<first.count {
            #expect(first[i] != base)
            for j in (i + 1)..<first.count {
                #expect(first[i] != first[j])
            }
        }
    }

    @MainActor
    @Test func mutateAndPickVariationAreSingleUndoSteps() {
        let state = AppState.forTests()
        let undo = UndoManager.groupedByHand()
        state.undoManager = undo
        let original = state.scene

        undo.asOneEvent { state.mutate(.shape, strength: .gentle, seed: 101) }
        #expect(state.scene.fractal != original.fractal)
        #expect(state.scene.camera == original.camera)
        #expect(undo.undoActionName == "Mutate Shape")

        undo.undo()
        #expect(state.scene == original)

        let variants = Mutation.variations(of: original, scope: .surface, strength: .medium, baseSeed: 202)
        undo.asOneEvent { state.applyVariation(variants[0], scope: .surface) }
        #expect(state.scene.material == variants[0].material)
        #expect(undo.undoActionName == "Pick Surface Variation")

        undo.undo()
        #expect(state.scene == original)
    }
}
