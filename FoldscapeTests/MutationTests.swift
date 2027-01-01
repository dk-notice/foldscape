import Foundation
import simd
import Testing
@testable import Foldscape

/// Scoped scene mutations (`Mutation`) and Variations grid behavior: deterministic per seed,
/// scoped strictly to Shape / Surface / Light (preserving framing and untouched parts), clamped
/// to valid ranges, and undoable in one step.
nonisolated struct MutationTests {
    @Test(.tags(.model)) func shapeMutationPreservesFramingAndLook() {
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

    @Test(.tags(.model)) func surfaceMutationOnlyChangesMaterial() {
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

    /// A driven channel ignores its plain slider, so Vary must move the driver or its tiles come
    /// out with the same finish. Drivers that are off stay as they are.
    @Test(.tags(.model)) func surfaceMutationMovesActiveDrivers() {
        var finish = SceneModel()
        finish.material.roughnessDriver.source = .curvature
        finish.material.metalDriver.source = .crease
        finish.material.coatDriver.source = .cavity
        var glow = SceneModel()
        glow.material.emissionDriver = .defaultEmission
        glow.material.emissionDriver.source = .crease
        let startingGlow = glow.material.emissionDriver.high
        for strength in Mutation.Strength.allCases {
            let finishes = Mutation.variations(of: finish, scope: .surface, strength: strength, baseSeed: 7).map(\.material)
            for driver in [\Material.roughnessDriver, \.metalDriver, \.coatDriver] {
                #expect(Set(finishes.map { [$0[keyPath: driver].low, $0[keyPath: driver].high] }).count > 4)
            }
            #expect(finishes.allSatisfy { $0.emissionDriver == finish.material.emissionDriver })

            let glows = Mutation.variations(of: glow, scope: .surface, strength: strength, baseSeed: 7).map(\.material)
            #expect(Set(glows.map(\.emissionDriver.high)).count > 4)
            #expect(glows.contains { $0.emissionDriver.high < startingGlow })
            #expect(glows.contains { $0.emissionDriver.high > startingGlow })
            #expect(glows.allSatisfy { $0.emissionDriver.low == 0 && $0.roughnessDriver == glow.material.roughnessDriver })
        }
    }

    /// Colors and Finish are the two halves of Surface (step 70c): each keeps what the other moves.
    /// The base has every finish effect on, so a half that leaked would show.
    @Test(.tags(.model)) func coloursAndFinishMutationsEachKeepTheOtherHalf() {
        var base = SceneModel()
        base.material.gradientEmissions[1] = 4
        base.material.roughnessDriver.source = .curvature
        base.material.metal = 0.6
        base.material.coat = 0.5
        base.material.sheen = 0.4
        base.material.bump = 0.3
        base.material.translucency = 0.3
        base.material.transmission = 0.8
        base.material.subsurface = 0.5
        base = base.clamped()

        /// `material` with every colour setting put back to the base's.
        func withBaseColours(_ material: Material) -> Material {
            var m = material
            let b = base.material
            m.gradientColours = b.gradientColours
            m.gradientCount = b.gradientCount
            m.gradientPositions = b.gradientPositions
            m.gradientMidpoints = b.gradientMidpoints
            m.gradientCurve = b.gradientCurve
            m.gradientRepeat = b.gradientRepeat
            m.gradientOffset = b.gradientOffset
            m.gradientSource = b.gradientSource
            m.gradientSourceMorph = b.gradientSourceMorph
            m.gradientClamp = b.gradientClamp
            m.gradientMin = b.gradientMin
            m.gradientMax = b.gradientMax
            m.top = b.top
            m.slopeAmount = b.slopeAmount
            m.slopeAngle = b.slopeAngle
            return m
        }

        for strength in Mutation.Strength.allCases {
            for seed: UInt64 in 1...12 {
                let colours = Mutation.apply(.colours, strength: strength, to: base, seed: seed)
                let finish = Mutation.apply(.finish, strength: strength, to: base, seed: seed)
                var expected = base
                expected.material = colours.material
                #expect(colours == expected, "Colors changed something outside the material")
                expected.material = finish.material
                #expect(finish == expected, "Finish changed something outside the material")

                #expect(colours.material != base.material)
                #expect(withBaseColours(colours.material) == base.material,
                        "\(strength) seed \(seed): Colors changed a finish setting")
                #expect(finish.material != base.material)
                #expect(withBaseColours(finish.material) == finish.material,
                        "\(strength) seed \(seed): Finish changed a colour setting")
                #expect(finish.clamped() == finish)
            }
        }
    }

    /// Finish also explores sheen, micro-bump and the light-through effects, which Surface leaves
    /// alone, but only where they are already on, and never switches one off.
    @Test(.tags(.model)) func finishMutationVariesOnlyTheEffectsThatAreOn() {
        let effects: [WritableKeyPath<Material, Double>] = [\.sheen, \.bump, \.translucency, \.transmission, \.subsurface]
        var lit = SceneModel()
        for effect in effects { lit.material[keyPath: effect] = 0.5 }
        for strength in Mutation.Strength.allCases {
            let on = Mutation.variations(of: lit, scope: .finish, strength: strength, baseSeed: 7).map(\.material)
            let off = Mutation.variations(of: SceneModel(), scope: .finish, strength: strength, baseSeed: 7).map(\.material)
            for effect in effects {
                #expect(Set(on.map { $0[keyPath: effect] }).count > 4)
                #expect(on.allSatisfy { $0[keyPath: effect] > 0 })
                #expect(off.allSatisfy { $0[keyPath: effect] == 0 })
            }
        }
    }

    /// A matte scene has little for Finish to vary: Roughness sits at the end of its band, where
    /// half the nudges are lost. Mutate Finish must still change it, or a click does nothing.
    @Test(.tags(.model)) func finishMutationAlwaysChangesAMatteScene() {
        let base = SceneModel()
        var shiny = base
        shiny.material.roughness = 0
        for strength in Mutation.Strength.allCases {
            for seed: UInt64 in 1...40 {
                #expect(Mutation.apply(.finish, strength: strength, to: base, seed: seed).material.roughness < 1,
                        "\(strength) seed \(seed) left a matte scene as it was")
                #expect(Mutation.apply(.finish, strength: strength, to: shiny, seed: seed).material.roughness > 0,
                        "\(strength) seed \(seed) left a polished scene as it was")
            }
        }
    }

    @Test(.tags(.model)) func lightMutationOnlyChangesLighting() {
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

    @Test(.tags(.model)) func gentleShapeMutationKeepsCentreInsideWedge() {
        let base = SceneModel()
        for seed: UInt64 in 1...16 {
            let mutated = Mutation.apply(.shape, strength: .gentle, to: base, seed: seed)
            for plane in mutated.fractal.planes {
                #expect(simd_dot(mutated.fractal.centre, plane.normal) - plane.offset >= -1e-6)
            }
        }
    }

    @Test(.tags(.model)) func variationsProducesEightDistinctDeterministicVariants() {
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
    @Test(.tags(.model)) func mutateAndPickVariationAreSingleUndoSteps() {
        let (state, undo) = AppState.forTestsWithUndo()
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
    @Test(.tags(.gpu)) func safeShapeVariationsAvoidsCameraInsideWithoutMovingCamera() async throws {
        let renderer = ReferenceImageTests.renderer
        let base = try SceneModel.builtInPreset("Bioluminescent Cavern")
        try #require(await renderer.isCameraInside(scene: base) == false)

        // Confirm the raw unprobed variation actually reproduces the inside-fractal condition.
        let raw = Mutation.variations(of: base, scope: .shape, strength: .wild, baseSeed: 1)
        try #require(await renderer.isCameraInside(scene: raw[6]) == true)

        let safeSlots = try #require(await renderer.safeShapeVariations(of: base, strength: .wild, baseSeed: 1, count: 8))
        #expect(safeSlots.count == 8)
        let safe = try safeSlots.enumerated().map { index, tile in
            try #require(tile, "slot \(index) unexpectedly returned nil")
        }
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
    @Test(.tags(.gpu)) func safeShapeMutationBacksOutCameraWhenAlreadyInsideSolid() async throws {
        let renderer = ReferenceImageTests.renderer
        let insideCamera = OrbitCamera(target: .zero, distance: 0.05, yaw: 30, pitch: 15, fieldOfView: 42)
        let trapped = SceneModel(camera: insideCamera, fractal: FurnaceTests.box)
        try #require(await renderer.isCameraInside(scene: trapped) == true)

        let safe = try #require(await renderer.safeShapeMutation(of: trapped, strength: .gentle, seed: 17))
        #expect(await renderer.isCameraInside(scene: safe) == false)
        #expect(safe.camera != trapped.camera)
        #expect(safe.camera.target == .zero)

        let (state, undo) = AppState.forTestsWithUndo()
        state.load(trapped, from: nil, actionName: "Load Trapped", countsAsSaved: true)

        undo.asOneEvent { state.applyVariation(safe, scope: .shape) }
        #expect(state.scene.fractal == safe.fractal)
        #expect(state.scene.camera == safe.camera)
        #expect(undo.undoActionName == "Pick Shape Variation")

        undo.undo()
        #expect(state.scene.fractal == trapped.fractal)
        #expect(state.scene.camera == trapped.camera)

        undo.redo()
        #expect(state.scene.fractal == safe.fractal)
        #expect(state.scene.camera == safe.camera)
    }

    /// Inspector "Mutate Shape" uses the same safe-shape resolver when wired by `MetalViewport`,
    /// re-rolling away from a colliding seed without moving the camera in one undo step.
    @MainActor
    @Test(.tags(.gpu)) func wiredMutateShapeAvoidsCameraInsideInOneUndoStep() async throws {
        let renderer = ReferenceImageTests.renderer
        let base = try SceneModel.builtInPreset("Bioluminescent Cavern")
        let collidingSeed = Mutation.variationSeed(baseSeed: 1, slot: 6)
        try #require(await renderer.isCameraInside(scene: Mutation.apply(.shape, strength: .wild, to: base, seed: collidingSeed)) == true)

        let (state, undo) = AppState.forTestsWithUndo()
        state.load(base, from: nil, actionName: "Load Preset", countsAsSaved: true)
        state.resolveMutation = { scope, scene, strength, seed, aspect, shownScene in
            await renderer.safeMutation(scope: scope, of: scene, strength: strength, seed: seed,
                                        aspect: aspect, shownScene: shownScene)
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
    @Test(.tags(.gpu)) func isCameraInsideDetectsDepthOfFieldLensOverlap() async throws {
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
    @Test(.tags(.model)) func shapeMutationHandlesTimelineCameraFallbackAndMidDragCancel() async {
        let (state, undo) = AppState.forTestsWithUndo()

        // Build a two-key timeline and park the cursor between keys.
        state.addKey()
        state.currentTime = 2
        state.set(\.fractal.scale, to: 2.2, actionName: "Key 2")
        state.scene.camera.yaw = 45
        state.addKey()
        state.currentTime = 1

        let beforeFallbackCamera = state.scene.camera
        var fallbackVariant = state.scene
        fallbackVariant.fractal.scale = 1.9
        fallbackVariant.camera.distance = 8.0

        undo.asOneEvent { state.applyVariation(fallbackVariant, scope: .shape) }
        #expect(state.scene.fractal.scale == 1.9)
        #expect(state.scene.camera.distance == 8.0)
        #expect(undo.undoActionName == "Pick Shape Variation")

        undo.undo()
        #expect(state.scene.fractal.scale != 1.9)
        #expect(state.scene.camera == beforeFallbackCamera)
        undo.redo()
        #expect(state.scene.fractal.scale == 1.9)
        #expect(state.scene.camera.distance == 8.0)
        #expect(undo.undoActionName == "Pick Shape Variation")

        // Also when parked directly on an existing Camera key, Undo/Redo restores and reapplies its camera.
        state.currentTime = 2
        let keyCameraBefore = state.scene.camera
        var keyFallback = state.scene
        keyFallback.fractal.scale = 2.6
        keyFallback.camera.distance = 9.5
        undo.asOneEvent { state.applyVariation(keyFallback, scope: .shape) }
        #expect(state.scene.fractal.scale == 2.6)
        #expect(state.scene.camera.distance == 9.5)
        undo.undo()
        #expect(state.scene.fractal.scale == 2.2)
        #expect(state.scene.camera == keyCameraBefore)
        undo.redo()
        #expect(state.scene.fractal.scale == 2.6)
        #expect(state.scene.camera.distance == 9.5)

        // Starting a slider drag while `mutate(.shape)` is awaiting cancels the probe.
        let beforeScale = state.scene.fractal.scale
        state.resolveMutation = { scope, scene, strength, seed, _, _ in
            await Task.yield()
            return Mutation.apply(scope, strength: strength, to: scene, seed: seed)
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
    @Test(.tags(.gpu)) func repeatedWildShapeMutationsStayVisibleAndOutsideCamera() async throws {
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
    @Test(.tags(.gpu)) func safeShapeMutationReturnsNilWhenFractalHasNoVisibleSolid() async {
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
    @Test(.tags(.gpu)) func safeShapeMutationFramesShapeWhenOffScreen() async throws {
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

    /// Chaining Wild shape mutations on dark-sky and fine-detail presets keeps every step outside,
    /// visible at Retina marcher detail (`detailHeight = 1440`), and visibly lit (never pitch black).
    @MainActor
    @Test(.tags(.gpu)) func repeatedWildShapeMutationsStayVisiblyLitAtRetinaDetail() async throws {
        let renderer = ReferenceImageTests.renderer
        for presetName in ["Gossamer Cage", "Shakudo Carapace", "Verdigris"] {
            var current = try SceneModel.builtInPreset(presetName)
            for step in 1...8 {
                let next = try #require(
                    await renderer.safeShapeMutation(of: current, strength: .wild, seed: UInt64(step) &* 251),
                    "\(presetName) step \(step) failed to find a usable mutation"
                )
                let pic = await renderer.probePicture(
                    scene: next, camera: next.camera, width: 16, height: 12,
                    detailHeight: ThumbnailRenderer.detailHeight
                )
                #expect(pic.startedInside == false, "\(presetName) step \(step) landed inside fractal")
                #expect(pic.hits.count >= 4, "\(presetName) step \(step) vanished at Retina detail (\(pic.hits.count) hits)")
                let brightness = try #require(await renderer.probeShadedBrightness(scene: next))
                #expect(brightness.litPixels >= 4, "\(presetName) step \(step) rendered dark (\(brightness.litPixels) lit pixels)")
                #expect(brightness.meanLuma >= 0.01, "\(presetName) step \(step) mean luma too low (\(brightness.meanLuma))")
                current = next
            }
        }
    }

    /// Wild Light mutations on a dark-sky scene can swing the sun behind the solid and render pitch
    /// black when unprobed; `safeMutation` / `safeVariations` re-roll to visibly lit lighting, and
    /// wired `AppState.mutate(.light)` commits the resolved result as one undo step.
    @MainActor
    @Test(.tags(.gpu)) func safeLightMutationAvoidsPitchBlackOnDarkSkyScene() async throws {
        let renderer = ReferenceImageTests.renderer
        var darkSky = SceneModel(
            camera: OrbitCamera(target: .zero, distance: 3.8, yaw: 0, pitch: 10, fieldOfView: 42),
            fractal: FurnaceTests.box
        )
        darkSky.lighting.skyBrightness = 0
        darkSky.lighting.lights = []
        darkSky.lighting.sunAzimuth = 10
        darkSky.lighting.sunElevation = 25
        darkSky.lighting.sunBrightness = 3.5

        let floor = await renderer.brightnessFloor(for: darkSky)
        try #require(floor.isActive)

        // Find a raw Wild light seed that swings the sun behind the box and fails the brightness floor.
        var darkSeed: UInt64?
        for seed: UInt64 in 1...64 {
            let raw = Mutation.apply(.light, strength: .wild, to: darkSky, seed: seed)
            if let b = await renderer.probeShadedBrightness(scene: raw), floor.passes(b) == false {
                darkSeed = seed
                break
            }
        }
        let failingSeed = try #require(darkSeed, "expected a raw Wild light seed to darken the black-sky box")

        let safe = try #require(
            await renderer.safeMutation(scope: .light, of: darkSky, strength: .wild, seed: failingSeed)
        )
        let safeBrightness = try #require(await renderer.probeShadedBrightness(scene: safe))
        #expect(floor.passes(safeBrightness))

        let grid = try #require(
            await renderer.safeVariations(scope: .light, of: darkSky, strength: .wild, baseSeed: failingSeed, count: 8)
        )
        #expect(grid.count == 8)
        for (index, slot) in grid.enumerated() {
            let tile = try #require(slot, "light variation \(index) unexpectedly returned nil")
            let b = try #require(await renderer.probeShadedBrightness(scene: tile))
            #expect(floor.passes(b), "light variation \(index) failed floor (\(b.litPixels) lit, luma \(b.meanLuma))")
        }

        // Verify wired `AppState.mutate(.light)` and `.surface` use `resolveMutation` in one undo step.
        let (state, undo) = AppState.forTestsWithUndo()
        state.load(darkSky, from: nil, actionName: "Load Dark Sky", countsAsSaved: true)
        state.resolveMutation = { scope, scene, strength, seed, aspect, shownScene in
            await renderer.safeMutation(scope: scope, of: scene, strength: strength, seed: seed,
                                        aspect: aspect, shownScene: shownScene)
        }
        state.mutate(.light, strength: .wild, seed: failingSeed)
        await state.shapeMutationTask?.value
        #expect(state.scene.lighting != darkSky.lighting)
        let appliedBrightness = try #require(await renderer.probeShadedBrightness(scene: state.scene))
        #expect(floor.passes(appliedBrightness))
        #expect(undo.undoActionName == "Mutate Light")
        undo.undo()
        #expect(state.scene.lighting == darkSky.lighting)

        state.mutate(.surface, strength: .wild, seed: 31)
        await state.shapeMutationTask?.value
        #expect(state.scene.material != darkSky.material)
        let surfaceBrightness = try #require(await renderer.probeShadedBrightness(scene: state.scene))
        #expect(floor.passes(surfaceBrightness))
        #expect(undo.undoActionName == "Mutate Surface")
        undo.undo()
        #expect(state.scene.material == darkSky.material)
    }

    /// Diagonal thin-lens disc sampling catches a DoF camera parked just off a box corner where all
    /// four cardinal rim points stay outside the solid while the diagonal rim clips inside.
    @MainActor
    @Test(.tags(.gpu)) func isCameraInsideDetectsDiagonalDepthOfFieldLensOverlap() async {
        let renderer = ReferenceImageTests.renderer
        // Box spans [-1, 1]³; camera sits at (1.02, 1.02, 0) looking along -z.
        // Cardinal offsets (±0.05, 0) and (0, ±0.05) keep x > 1 or y > 1, staying outside;
        // diagonal offset (-0.035, -0.035) enters (0.985, 0.985, 0) inside the box.
        let cornerCamera = OrbitCamera(target: [1.02, 1.02, -1], distance: 1.0, yaw: 0, pitch: 0, fieldOfView: 42)
        var sharp = SceneModel(camera: cornerCamera, fractal: FurnaceTests.box)
        sharp.lens.aperture = 0
        #expect(await renderer.isCameraInside(scene: sharp) == false)

        var shallowDoF = sharp
        shallowDoF.lens.aperture = 0.05
        #expect(await renderer.isCameraInside(scene: shallowDoF) == true)
    }

    /// When a base scene has no reachable solid, `safeShapeVariations` leaves failed slots as `nil`
    /// (never emitting an unprobed `startedInside` tile, duplicate, or unchanged `base`).
    @MainActor
    @Test(.tags(.gpu)) func safeShapeVariationsNeverEmitsStartedInsideFallback() async throws {
        let renderer = ReferenceImageTests.renderer
        var empty = SceneModel()
        empty.fractal.scale = 3.0
        empty.fractal.shape.size = 0.01
        for i in empty.fractal.planes.indices {
            empty.fractal.planes[i].offset = 2.0
        }
        let tiles = try #require(
            await renderer.safeShapeVariations(of: empty, strength: .wild, baseSeed: 7, count: 8)
        )
        #expect(tiles.count == 8)
        #expect(tiles.allSatisfy { $0 == nil })
    }

    /// Item 5(b): `safeVariations` leaves failed Light/Surface slots as `nil` rather than filling
    /// them with duplicates or the unchanged base scene.
    @MainActor
    @Test(.tags(.gpu)) func safeLookVariationsLeavesFailedSlotsNil() async throws {
        let renderer = ReferenceImageTests.renderer
        let base = SceneModel()
        let impossibleFloor = Renderer.BrightnessFloor(minLitPixels: 192, minMeanLuma: 0.99)
        let slots = try #require(
            await renderer.safeVariations(
                scope: .light, of: base, strength: .wild, baseSeed: 9, count: 4,
                brightnessFloorOverride: impossibleFloor
            )
        )
        #expect(slots.count == 4)
        #expect(slots.allSatisfy { $0 == nil })
    }

    /// Item 4: `safeLookMutation` must return nil when no candidate meets `brightnessFloor`,
    /// rather than falling back to a sub-floor candidate just because it has >= 4 lit pixels.
    @MainActor
    @Test(.tags(.gpu)) func safeLookMutationReturnsNilWhenNoCandidateMeetsBrightnessFloor() async {
        let renderer = ReferenceImageTests.renderer
        let base = SceneModel()
        let impossibleFloor = Renderer.BrightnessFloor(minLitPixels: 192, minMeanLuma: 0.99)
        let result = await renderer.safeLookMutation(
            scope: .light, of: base, strength: .wild, seed: 7, brightnessFloor: impossibleFloor
        )
        #expect(result == nil)
    }

    /// Item 5(a): a nil GPU probe is unverified and must reject the candidate across
    /// `safeLookMutation`, `probeShapeCandidate`, and `isCameraInside`.
    @MainActor
    @Test(.tags(.gpu)) func nilProbesAreRejectedAsUnverified() async {
        let renderer = ReferenceImageTests.renderer
        let base = SceneModel()

        let lookResult = await renderer.safeLookMutation(
            scope: .light, of: base, strength: .gentle, seed: 3,
            brightnessFloor: .recovery,
            brightnessProbe: { _ in nil }
        )
        #expect(lookResult == nil)

        let shapeState = await renderer.probeShapeCandidate(
            scene: base, minHits: 4, brightnessFloor: .recovery,
            brightnessProbe: { _ in nil }
        )
        #expect(shapeState == .notVisible)

        let insideResult = await renderer.isCameraInside(scene: base, distanceProbe: { _, _ in nil })
        #expect(insideResult == true)

        var dofScene = base
        dofScene.lens.aperture = 0.05
        let dofShapeState = await renderer.probeShapeCandidate(
            scene: dofScene, minHits: 4, brightnessFloor: .none,
            distanceProbe: { _, _ in nil }
        )
        #expect(dofShapeState == .notVisible)
    }

    /// Item 6: when a mutation resolver returns nil without cancellation, `mutate` beeps;
    /// when cancelled mid-flight, it stays silent.
    @MainActor
    @Test(.tags(.model)) func mutateBeepsWhenResolverFindsNothingAndStaysSilentOnCancel() async {
        let state = AppState.forTests()
        var beeps = 0
        state.onBeep = { beeps += 1 }
        state.resolveMutation = { _, _, _, _, _, _ in nil }

        state.mutate(.light, strength: .wild, seed: 11)
        await state.shapeMutationTask?.value
        #expect(beeps == 1)

        state.resolveMutation = { _, _, _, _, _, _ in
            await Task.yield()
            return nil
        }
        state.mutate(.shape, strength: .wild, seed: 12)
        state.cancelShapeMutation()
        await state.shapeMutationTask?.value
        #expect(beeps == 1)

        // Moving on (e.g. orbiting the camera while a shape probe is in flight) also stays silent.
        state.resolveMutation = { _, _, _, _, _, _ in
            await Task.yield()
            return nil
        }
        state.mutate(.shape, strength: .wild, seed: 13)
        state.scene.camera.yaw += 15
        await state.shapeMutationTask?.value
        #expect(beeps == 1)
    }

    /// Review item 12: Gentle mutation must never snap a setting inward when the scene starts
    /// outside the narrower default mutation band (e.g. smoothness 1.5, pre-rotation 90°,
    /// wide cutout offset/radius, scale near range edge, large shape size).
    @Test(.tags(.model)) func gentleMutationDoesNotSnapOutOfBandSettingsInward() {
        var sliceScene = SceneModel()
        sliceScene.fractal.scale = 1.20
        sliceScene.fractal.planes[0].offset = 1.4
        sliceScene.fractal.preTransform.rotation = SIMD3(90, -120, 75)
        sliceScene.fractal.shape.size = 1.9
        sliceScene.fractal.boxFold = true
        sliceScene.fractal.boxFoldLimit = 3.5
        sliceScene.fractal.sphereFold = true
        sliceScene.fractal.sphereOuterRadius = 3.5
        sliceScene.fractal.sphereInnerRadius = 0.05
        sliceScene.fractal.foldSmoothness = 1.5
        sliceScene.fractal.cutout = Cutout(kind: .slice, azimuth: -120, elevation: 20, offset: 8.0)
        sliceScene.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 0, sliceW: 3.2, centreW: 1.9)

        var sphereScene = sliceScene
        sphereScene.fractal.scale = 2.96
        sphereScene.fractal.shape.size = 0.11
        sphereScene.fractal.cutout = Cutout(kind: .sphere, center: SIMD3(8, -9, 6), radius: 12.0)

        let k = 0.35  // Mutation.Strength.gentle.factor
        for seed: UInt64 in 1...24 {
            let m = Mutation.apply(.shape, strength: .gentle, to: sliceScene, seed: seed).fractal
            #expect(abs(m.foldSmoothness - 1.5) <= 0.12 * k + 1e-9, "seed \(seed) snapped smoothness to \(m.foldSmoothness)")
            for axis in 0..<3 {
                #expect(abs(m.preTransform.rotation[axis] - sliceScene.fractal.preTransform.rotation[axis]) <= 16.0 * k + 1e-9,
                        "seed \(seed) snapped pre-rotation[\(axis)] to \(m.preTransform.rotation[axis])")
            }
            #expect(abs(m.scale - 1.20) <= 0.24 * k + 1e-9, "seed \(seed) snapped scale to \(m.scale)")
            #expect(abs(m.planes[0].offset - 1.4) <= 0.18 * k + 1e-9, "seed \(seed) snapped plane offset to \(m.planes[0].offset)")
            #expect(m.shape.size >= 1.9 * exp(-0.14 * k) - 1e-9 && m.shape.size <= BaseShape.sizeRange.upperBound,
                    "seed \(seed) snapped shape size to \(m.shape.size)")
            #expect(m.boxFoldLimit >= 3.5 * exp(-0.2 * k) - 1e-9, "seed \(seed) snapped boxFoldLimit to \(m.boxFoldLimit)")
            #expect(m.sphereOuterRadius >= 3.5 * exp(-0.18 * k) - 1e-9, "seed \(seed) snapped sphereOuterRadius to \(m.sphereOuterRadius)")
            #expect(m.sphereInnerRadius <= 0.05 * exp(0.2 * k) + 1e-9, "seed \(seed) snapped sphereInnerRadius to \(m.sphereInnerRadius)")
            #expect(abs(m.cutout.offset - 8.0) <= 0.35 * k + 1e-9, "seed \(seed) snapped cutout offset to \(m.cutout.offset)")
            #expect(abs(m.slice4D.sliceW - 3.2) <= 0.35 * k + 1e-9, "seed \(seed) snapped sliceW to \(m.slice4D.sliceW)")
            #expect(abs(m.slice4D.centreW - 1.9) <= 0.25 * k + 1e-9, "seed \(seed) snapped centreW to \(m.slice4D.centreW)")

            let s = Mutation.apply(.shape, strength: .gentle, to: sphereScene, seed: seed).fractal
            #expect(abs(s.scale - 2.96) <= 0.24 * k + 1e-9, "seed \(seed) snapped high scale to \(s.scale)")
            #expect(s.shape.size <= 0.11 * exp(0.14 * k) + 1e-9, "seed \(seed) snapped small shape size to \(s.shape.size)")
            #expect(s.cutout.radius >= 12.0 * exp(-0.18 * k) - 1e-9, "seed \(seed) snapped sphere cutout radius to \(s.cutout.radius)")
            for axis in 0..<3 {
                #expect(abs(s.cutout.center[axis] - sphereScene.fractal.cutout.center[axis]) <= 0.2 * k + 1e-9,
                        "seed \(seed) snapped sphere cutout center[\(axis)] to \(s.cutout.center[axis])")
            }

            // Surface and Light out-of-band values also stay near their starting values under Gentle.
            var surfaceScene = SceneModel()
            surfaceScene.material.roughness = 0.02
            surfaceScene.material.gradientRepeat = 8.5
            surfaceScene.material.gradientEmissions[0] = 60.0
            let mat = Mutation.apply(.surface, strength: .gentle, to: surfaceScene, seed: seed).material
            #expect(abs(mat.roughness - 0.02) <= 0.22 * k + 1e-9, "seed \(seed) snapped roughness to \(mat.roughness)")
            #expect(mat.gradientRepeat >= 8.5 * exp(-0.45 * k) - 1e-9, "seed \(seed) snapped gradientRepeat to \(mat.gradientRepeat)")
            #expect(mat.gradientEmissions[0] >= 60.0 * exp(-0.35 * k) - 1e-9, "seed \(seed) snapped emission to \(mat.gradientEmissions[0])")

            var lightScene = SceneModel()
            lightScene.lighting.sunElevation = 89.0
            lightScene.lighting.sunSize = 40.0
            lightScene.lighting.sunBrightness = 16.0
            lightScene.lighting.skyBrightness = 8.0
            let lit = Mutation.apply(.light, strength: .gentle, to: lightScene, seed: seed).lighting
            #expect(abs(lit.sunElevation - 89.0) <= 28.0 * k + 1e-9, "seed \(seed) snapped sunElevation to \(lit.sunElevation)")
            #expect(lit.sunSize >= 40.0 * exp(-0.65 * k) - 1e-9, "seed \(seed) snapped sunSize to \(lit.sunSize)")
            #expect(lit.sunBrightness >= 16.0 * exp(-0.4 * k) - 1e-9, "seed \(seed) snapped sunBrightness to \(lit.sunBrightness)")
            #expect(lit.skyBrightness >= 8.0 * exp(-0.45 * k) - 1e-9, "seed \(seed) snapped skyBrightness to \(lit.skyBrightness)")
        }
    }

    /// Review item 13: a small or distant shape with 1–3 hits on the 16×12 probe grid must still
    /// accept valid Gentle shape mutations without rejecting every candidate or jumping the camera.
    @MainActor
    @Test(.tags(.gpu)) func safeShapeMutationKeepsFramingForSmallDistantShape() async throws {
        let renderer = ReferenceImageTests.renderer
        var distant = SceneModel()
        distant.camera.target = [0.4, 0.2, 0]
        // Find a camera distance where the default shape sits cleanly in view with 1–2 grid hits.
        var foundDistance: Double?
        var baseHits = 0
        for distance in stride(from: 24.0, through: 90.0, by: 2.0) {
            distant.camera.distance = distance
            let pic = await renderer.probePicture(
                scene: distant, camera: distant.camera, width: 16, height: 12,
                detailHeight: ThumbnailRenderer.detailHeight
            )
            if (1...2).contains(pic.hits.count) && !pic.startedInside {
                foundDistance = distance
                baseHits = pic.hits.count
                break
            }
        }
        let distance = try #require(foundDistance, "expected a distance producing 1–2 probe hits")
        distant.camera.distance = distance

        let mutated = try #require(
            await renderer.safeShapeMutation(of: distant, strength: .gentle, seed: 42),
            "distant shape (\(baseHits) hits at dist \(distance)) returned nil"
        )
        #expect(mutated.camera == distant.camera,
                "distant shape (\(baseHits) hits at dist \(distance)) rejected every in-frame candidate and jumped camera to dist \(mutated.camera.distance)")
        #expect(mutated.fractal != distant.fractal)

        // Check an 8-tile Vary grid too: all 8 slots should keep the user's framing.
        let grid = try #require(
            await renderer.safeShapeVariations(of: distant, strength: .gentle, baseSeed: 1, count: 8)
        )
        for (index, slot) in grid.enumerated() {
            let tile = try #require(slot, "distant slot \(index) returned nil")
            #expect(tile.camera == distant.camera,
                    "distant slot \(index) (\(baseHits) hits at dist \(distance)) jumped camera to dist \(tile.camera.distance)")
        }
    }

    /// Mutation probes use the viewport's aspect ratio instead of a hardcoded 4:3 grid, so a shape
    /// framed off to the side of a wide window stays usable and keeps its framing across Mutate.
    @MainActor
    @Test(.tags(.gpu)) func mutationProbesUseViewportAspect() async throws {
        let renderer = ReferenceImageTests.renderer
        var offCenter = SceneModel(
            camera: OrbitCamera(target: [0, 0, 0], distance: 5, yaw: 0, pitch: 0, fieldOfView: 42),
            fractal: FurnaceTests.box
        )
        // Even at the back face z = -0.7 (distance 5.7), 4:3 reaches x ≈ ±2.92 while 3:1 reaches ±4.95 at z = 0.7.
        offCenter.placement = Placement(position: [3.8, 0, 0], size: 0.7)

        let narrowState = await renderer.probeShapeCandidate(
            scene: offCenter, minHits: 4, brightnessFloor: .none, aspect: 4.0 / 3.0
        )
        #expect(narrowState == .notVisible)

        let wideState = await renderer.probeShapeCandidate(
            scene: offCenter, minHits: 4, brightnessFloor: .none, aspect: 3.0
        )
        #expect(wideState == .usable)

        let state = AppState.forTests()
        state.load(offCenter, from: nil, actionName: "Load Wide", countsAsSaved: true)
        state.viewport.renderProgress.report(
            samples: 1, target: 32, isPreview: false, pixelSize: SIMD2(900, 300), previewScale: 1
        )
        var receivedAspect: Double?
        state.resolveMutation = { scope, scene, strength, seed, aspect, shownScene in
            receivedAspect = aspect
            return await renderer.safeMutation(scope: scope, of: scene, strength: strength, seed: seed,
                                               aspect: aspect, shownScene: shownScene)
        }
        state.mutate(.shape, strength: .gentle, seed: 42)
        await state.shapeMutationTask?.value

        #expect(receivedAspect == 3.0)
        #expect(state.scene.fractal != offCenter.fractal)
        #expect(state.scene.camera == offCenter.camera)
    }

    /// When the Mixer is active, mutation probes evaluate the mixed `shownScene` (catching collisions
    /// that only happen in the blend) while still editing End A without double-blending B, and
    /// changing Mixer amount mid-probe discards the stale result.
    @MainActor
    @Test(.tags(.gpu)) func mutationProbesEvaluateMixedShownScene() async throws {
        let renderer = ReferenceImageTests.renderer
        var endA = SceneModel(
            camera: OrbitCamera(target: [0, 0, 0], distance: 1.55, yaw: 0, pitch: 0, fieldOfView: 42),
            fractal: FurnaceTests.box
        )
        endA.fractal.shape.size = 1.0
        var endB = endA
        endB.fractal.shape.size = 2.0
        var mixer = Mixer()
        mixer.b = Mixer.Channel(name: "Big Box", from: endB)
        mixer.amount = 0.5  // blended box half-side is 1.50; camera at 1.55 sits 0.05 outside

        // Find a seed whose raw End A mutation stays outside on A alone, yet engulfs the camera when mixed 50% with B.
        var collidingSeed: UInt64?
        for seed: UInt64 in 1...64 {
            let raw = Mutation.apply(.shape, strength: .wild, to: endA, seed: seed)
            let unmixedInside = await renderer.isCameraInside(scene: raw)
            let mixedInside = await renderer.isCameraInside(scene: mixer.applied(to: raw))
            if !unmixedInside && mixedInside {
                collidingSeed = seed
                break
            }
        }
        let seed = try #require(collidingSeed, "expected a seed that only collides in the 50% mix")

        let state = AppState.forTests()
        state.load(endA, from: nil, actionName: "Load Mix Base", countsAsSaved: true)
        state.setMixer(mixer, actionName: "Set Mix")
        state.resolveMutation = { scope, scene, strength, seed, aspect, shownScene in
            await renderer.safeMutation(scope: scope, of: scene, strength: strength, seed: seed,
                                        aspect: aspect, shownScene: shownScene)
        }

        state.mutate(.shape, strength: .wild, seed: seed)
        await state.shapeMutationTask?.value

        #expect(state.scene.fractal != endA.fractal)
        #expect(state.scene.camera == endA.camera)
        #expect(await renderer.isCameraInside(scene: state.shownScene) == false)
        // End A was mutated cleanly rather than double-blended toward B (size 2.0).
        #expect(state.scene.fractal.shape.size < 1.15)

        // Changing Mixer amount while a probe is in flight drops the stale mutation silently.
        let beforeStale = state.scene.fractal
        var beeps = 0
        state.onBeep = { beeps += 1 }
        state.resolveMutation = { _, base, _, _, _, _ in
            await Task.yield()
            var moved = base
            moved.fractal.shape.size = 0.4
            return moved
        }
        state.mutate(.shape, strength: .gentle, seed: 99)
        var changedMixer = state.mixer
        changedMixer.amount = 0.25
        state.setMixer(changedMixer, actionName: "Adjust Mix")
        await state.shapeMutationTask?.value
        #expect(state.scene.fractal == beforeStale)
        #expect(beeps == 0)
    }

    /// While Custom Camera preview is active, `mutate(.shape)` probes from the custom camera, routes
    /// any last-resort camera fallback into `customCamera` without touching `scene.camera` or
    /// Timeline Camera keys, and drops stale results if Custom Camera is toggled mid-probe.
    @MainActor
    @Test(.tags(.model)) func mutationHonorsCustomCameraFallbackAndToggleStaleness() async {
        let state = AppState.forTests()
        state.addKey()
        let keyCamera = state.scene.camera
        state.setCustomCamera(true)
        var customView = keyCamera
        customView.yaw = 75
        customView.distance = 3.2
        state.storeCustomCamera(customView)

        // 1. Normal mutation receives `customCamera` in `base.camera` and leaves both cameras alone.
        var probedBaseCamera: OrbitCamera?
        state.resolveMutation = { _, base, _, _, _, _ in
            probedBaseCamera = base.camera
            var mutated = base
            mutated.fractal.scale = base.fractal.scale + 0.1
            return mutated
        }
        state.mutate(.shape, strength: .gentle, seed: 1)
        await state.shapeMutationTask?.value
        #expect(probedBaseCamera == customView)
        #expect(state.scene.camera == keyCamera)
        #expect(state.customCamera == customView)

        // 2. Last-resort camera fallback updates `customCamera` without modifying Timeline Camera keys.
        var backedOut = customView
        backedOut.distance = 9.0
        state.resolveMutation = { _, base, _, _, _, _ in
            var mutated = base
            mutated.fractal.scale = base.fractal.scale + 0.1
            mutated.camera = backedOut
            return mutated
        }
        state.mutate(.shape, strength: .gentle, seed: 2)
        await state.shapeMutationTask?.value
        #expect(state.scene.camera == keyCamera)
        #expect(state.customCamera == backedOut)

        // 3. Toggling Custom Camera off mid-probe drops the stale result silently.
        let beforeScale = state.scene.fractal.scale
        var beeps = 0
        state.onBeep = { beeps += 1 }
        state.resolveMutation = { _, base, _, _, _, _ in
            await Task.yield()
            var mutated = base
            mutated.fractal.scale = base.fractal.scale + 0.25
            return mutated
        }
        state.mutate(.shape, strength: .gentle, seed: 3)
        state.setCustomCamera(false)
        await state.shapeMutationTask?.value
        #expect(state.scene.fractal.scale == beforeScale)
        #expect(beeps == 0)
    }
}
