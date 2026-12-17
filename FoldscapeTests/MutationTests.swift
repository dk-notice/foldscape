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

    /// Reproduces the v2.0 red-tile bug on a real preset: raw Wild shape variation slot 6 on
    /// Bioluminescent Cavern expands past the camera (`startedInside`), while `safeShapeVariations`
    /// re-rolls to 8 distinct outside shapes without moving the camera.
    @MainActor
    @Test func safeShapeVariationsAvoidsCameraInsideWithoutMovingCamera() async throws {
        let renderer = ReferenceImageTests.renderer
        let base = try SceneModel.builtInPreset("Bioluminescent Cavern")
        try #require(await renderer.isCameraInside(scene: base) == false)

        // Confirm the raw unprobed variation actually reproduces the inside-fractal condition.
        let raw = Mutation.variations(of: base, scope: .shape, strength: .wild, baseSeed: 1)
        try #require(await renderer.isCameraInside(scene: raw[6]) == true)

        let safe = try #require(await renderer.safeShapeVariations(of: base, strength: .wild, baseSeed: 1, count: 8))
        #expect(safe.count == 8)
        for i in 0..<safe.count {
            let probe = await renderer.probePicture(scene: safe[i], camera: safe[i].camera, width: 16, height: 12)
            #expect(probe.startedInside == false, "slot \(i) landed inside fractal")
            #expect(probe.hits.count >= 8, "slot \(i) had too few visible hits (\(probe.hits.count))")
            #expect(safe[i].camera == base.camera, "slot \(i) moved camera unnecessarily")
            #expect(safe[i].fractal != base.fractal)
            for j in (i + 1)..<safe.count {
                #expect(safe[i].fractal != safe[j].fractal)
            }
        }
    }

    /// Last-resort fallback: when the camera is already deep inside the solid (every shape retry
    /// still encloses it), `safeShapeMutation` backs the camera out via `getOut`, and adopting that
    /// variation moves the camera with it while recording one undo step for the fractal change.
    @MainActor
    @Test func safeShapeMutationBacksOutCameraWhenAlreadyInsideSolid() async throws {
        let renderer = ReferenceImageTests.renderer
        let insideCamera = OrbitCamera(target: .zero, distance: 0.05, yaw: 30, pitch: 15, fieldOfView: 42)
        let trapped = SceneModel(camera: insideCamera, fractal: FurnaceTests.box)
        try #require(await renderer.isCameraInside(scene: trapped) == true)

        let safe = try #require(await renderer.safeShapeMutation(of: trapped, strength: .gentle, seed: 17))
        #expect(await renderer.isCameraInside(scene: safe) == false)
        #expect(safe.camera != trapped.camera)
        #expect(safe.camera.target == .zero)

        let state = AppState.forTests()
        let undo = UndoManager.groupedByHand()
        state.undoManager = undo
        state.load(trapped, from: nil, actionName: "Load Trapped", countsAsSaved: true)

        undo.asOneEvent { state.applyVariation(safe, scope: .shape) }
        #expect(state.scene.fractal == safe.fractal)
        #expect(state.scene.camera == safe.camera)
        #expect(undo.undoActionName == "Pick Shape Variation")

        undo.undo()
        #expect(state.scene.fractal == trapped.fractal)
    }

    /// Inspector "Mutate Shape" uses the same safe-shape resolver when wired by `MetalViewport`,
    /// re-rolling away from a colliding seed without moving the camera in one undo step.
    @MainActor
    @Test func wiredMutateShapeAvoidsCameraInsideInOneUndoStep() async throws {
        let renderer = ReferenceImageTests.renderer
        let base = try SceneModel.builtInPreset("Bioluminescent Cavern")
        let collidingSeed = Mutation.variationSeed(baseSeed: 1, slot: 6)
        try #require(await renderer.isCameraInside(scene: Mutation.apply(.shape, strength: .wild, to: base, seed: collidingSeed)) == true)

        let state = AppState.forTests()
        let undo = UndoManager.groupedByHand()
        state.undoManager = undo
        state.load(base, from: nil, actionName: "Load Preset", countsAsSaved: true)
        state.resolveShapeMutation = { scene, strength, seed in
            await renderer.safeShapeMutation(of: scene, strength: strength, seed: seed)
        }

        state.mutate(.shape, strength: .wild, seed: collidingSeed)
        await state.shapeMutationTask?.value

        #expect(state.scene.fractal != base.fractal)
        #expect(state.scene.camera == base.camera)
        #expect(await renderer.isCameraInside(scene: state.scene) == false)
        #expect(undo.undoActionName == "Mutate Shape")

        undo.undo()
        #expect(state.scene.fractal == base.fractal)
    }

    /// When depth of field is on, a camera barely outside a face whose lens disc clips into the
    /// fractal is also caught as inside so DoF tiles don't tint red.
    @MainActor
    @Test func isCameraInsideDetectsDepthOfFieldLensOverlap() async throws {
        let renderer = ReferenceImageTests.renderer
        // Box spans [-1, 1]³; camera sits at x = 1.02 looking along -z, so `-right` reaches into x < 1.
        let edgeCamera = OrbitCamera(target: [1.02, 0, -1], distance: 1.0, yaw: 0, pitch: 0, fieldOfView: 42)
        var sharp = SceneModel(camera: edgeCamera, fractal: FurnaceTests.box)
        sharp.lens.aperture = 0
        #expect(await renderer.isCameraInside(scene: sharp) == false)

        var shallowDoF = sharp
        shallowDoF.lens.aperture = 0.05  // lensRadius = 0.05 > 0.02 gap to the box face
        #expect(await renderer.isCameraInside(scene: shallowDoF) == true)
    }

    /// A shape variation with a `getOut` camera fallback between Camera timeline keys stays one
    /// undo step with its own action name across Undo and Redo, and starting a slider drag cancels
    /// an in-flight `mutate(.shape)` probe so it cannot leak into the drag's undo group.
    @MainActor
    @Test func shapeMutationHandlesTimelineCameraFallbackAndMidDragCancel() async {
        let state = AppState.forTests()
        let undo = UndoManager.groupedByHand()
        state.undoManager = undo

        // Build a two-key timeline and park the cursor between keys.
        state.addKey()
        state.currentTime = 2
        state.set(\.fractal.scale, to: 2.2, actionName: "Key 2")
        state.scene.camera.yaw = 45
        state.addKey()
        state.currentTime = 1

        var fallbackVariant = state.scene
        fallbackVariant.fractal.scale = 1.9
        fallbackVariant.camera.distance = 8.0

        undo.asOneEvent { state.applyVariation(fallbackVariant, scope: .shape) }
        #expect(state.scene.fractal.scale == 1.9)
        #expect(state.scene.camera.distance == 8.0)
        #expect(undo.undoActionName == "Pick Shape Variation")

        undo.undo()
        #expect(state.scene.fractal.scale != 1.9)
        undo.redo()
        #expect(state.scene.fractal.scale == 1.9)
        #expect(undo.undoActionName == "Pick Shape Variation")

        // Starting a slider drag while `mutate(.shape)` is awaiting cancels the probe.
        let beforeScale = state.scene.fractal.scale
        state.resolveShapeMutation = { scene, strength, seed in
            await Task.yield()
            return Mutation.apply(.shape, strength: strength, to: scene, seed: seed)
        }
        state.mutate(.shape, strength: .wild, seed: 99)
        state.beginEditDrag()
        await state.shapeMutationTask?.value
        state.endEditDrag(actionName: "Drag")
        #expect(state.scene.fractal.scale == beforeScale)
    }

    /// Chaining repeated Wild shape mutations on dark-sky `Bioluminescent Cavern` (which previously
    /// drifted into an empty/black fractal by step 3) keeps every step both outside and visible.
    @MainActor
    @Test func repeatedWildShapeMutationsStayVisibleAndOutsideCamera() async throws {
        let renderer = ReferenceImageTests.renderer
        var current = try SceneModel.builtInPreset("Bioluminescent Cavern")
        for step in 1...25 {
            let next = try #require(
                await renderer.safeShapeMutation(of: current, strength: .wild, seed: UInt64(step) &* 137),
                "step \(step) failed to find a visible mutation"
            )
            let pic = await renderer.probePicture(scene: next, camera: next.camera, width: 16, height: 16)
            #expect(pic.startedInside == false, "step \(step) landed inside fractal")
            #expect(pic.hits.count >= 8, "step \(step) vanished/left view (\(pic.hits.count) hits)")
            #expect(next.fractal != current.fractal)
            current = next
        }
    }

    /// When every candidate produces an empty fractal (no surface anywhere in space),
    /// `safeShapeMutation` returns nil rather than stranding `Mutate Shape` on a blank scene.
    @MainActor
    @Test func safeShapeMutationReturnsNilWhenFractalHasNoVisibleSolid() async {
        let renderer = ReferenceImageTests.renderer
        var empty = SceneModel()
        empty.fractal.scale = 3.0
        empty.fractal.shape.size = 0.01
        for i in empty.fractal.planes.indices {
            empty.fractal.planes[i].offset = 2.0
        }
        let result = await renderer.safeShapeMutation(of: empty, strength: .gentle, seed: 42)
        #expect(result == nil)
    }

    /// When a solid shape sits completely outside the camera's view (not inside, zero hits),
    /// `safeShapeMutation` recovers by reframing the shape via `frameShape`.
    @MainActor
    @Test func safeShapeMutationFramesShapeWhenOffScreen() async throws {
        let renderer = ReferenceImageTests.renderer
        // Camera shifted +20 along x looking down -z, completely missing the box at the origin.
        let away = OrbitCamera(target: [20, 0, 0], distance: 5, yaw: 0, pitch: 0, fieldOfView: 42)
        let offscreen = SceneModel(camera: away, fractal: FurnaceTests.box)
        let before = await renderer.probePicture(scene: offscreen, camera: offscreen.camera, width: 16, height: 12)
        try #require(before.startedInside == false && before.hits.isEmpty)

        let recovered = try #require(await renderer.safeShapeMutation(of: offscreen, strength: .gentle, seed: 11))
        let after = await renderer.probePicture(scene: recovered, camera: recovered.camera, width: 16, height: 12)
        #expect(after.startedInside == false)
        #expect(after.hits.count >= 4)
        #expect(recovered.camera != offscreen.camera)
    }
}
