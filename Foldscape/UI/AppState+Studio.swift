import Foundation

/// Visual hunting studio actions on `AppState`: Scoped Mutate, 3×3 Variations grid, Pin Snapshot
/// strip (`⌘B`), and Mixer Shuffle B.
extension AppState {
    // MARK: Scoped Mutate & Variations

    /// Mutates one scope (Shape, Surface, or Light) at the chosen strength as one undo step.
    func mutate(_ scope: Mutation.Scope, strength: Mutation.Strength? = nil, seed: UInt64? = nil) {
        let strength = strength ?? mutationStrength
        let nextSeed = seed ?? nextStudioSeed()
        let mutated = Mutation.apply(scope, strength: strength, to: scene, seed: nextSeed)
        applyMutatedScene(mutated, scope: scope, actionName: scope.actionName)
    }

    /// Applies a scene picked from the 3×3 Variations grid as one undo step, preserving the camera.
    func applyVariation(_ variant: SceneModel, scope: Mutation.Scope) {
        applyMutatedScene(variant, scope: scope, actionName: "Pick \(scope.name) Variation")
    }

    private func applyMutatedScene(_ mutated: SceneModel, scope: Mutation.Scope, actionName: String) {
        switch scope {
        case .shape:
            set(\.fractal, to: mutated.fractal, actionName: actionName)
        case .surface:
            set(\.material, to: mutated.material, actionName: actionName)
        case .light:
            set(\.lighting, to: mutated.lighting, actionName: actionName)
        }
    }

    /// Opens the 3×3 Variations grid scoped to `scope` (or the current tab's scope).
    func openVariations(scope: Mutation.Scope? = nil) {
        if let scope {
            variationsScope = scope
        } else {
            switch inspectorTab {
            case .shape: variationsScope = .shape
            case .surface: variationsScope = .surface
            case .light: variationsScope = .light
            case .camera: break
            }
        }
        rerollVariations()
        showsVariations = true
    }

    func rerollVariations() {
        variationsSeed = nextStudioSeed()
    }

    func nextStudioSeed() -> UInt64 {
        studioSeedCounter &+= 1
        // Combine monotonic counter with wall time bits in live use while allowing tests to pass explicit seeds.
        return studioSeedCounter &* 0x9E37_79B9_7F4A_7C15 ^ 0xD1B5_4A32_D192_ED03
    }
}
