import Foundation
import simd
import Testing
@testable import Foldscape

/// 4D KIFS slice animations (step 55): optional 4th coordinate `w`, 4D mirror folds, symmetric
/// `(u, w)` unfold angle, and 4D hyperplane slice tilt (`Fractal.slice4D`).
/// Guards decoding defaults, clamping, 0°/360° loop closure, Reset isolation, Mutation preservation,
/// Swap-symmetric straight-angle and 3D↔4D blending, pipeline gating, bit-identity when off, and
/// GPU rendering across a full 360° loop and combined with Softness + Cutout.
nonisolated struct Slice4DTests {
    // MARK: Model & helpers

    @Test(.tags(.model)) func missingSlice4DDecodesAsOff() throws {
        let missing = try JSONDecoder().decode(Fractal.self, from: Data(#"{"iterations": 8, "scale": 2.0}"#.utf8))
        #expect(missing.slice4D == Slice4D())
        #expect(missing.slice4D.isEnabled == false)
        #expect(missing.slice4D.centreW == 0.5)
    }

    @Test(.tags(.model)) func clampingBoundsRangesAndHandlesNaN() {
        let raw = Slice4D(isEnabled: true, foldAngle: 9999, sliceW: -10, centreW: -1.5,
                          xw: -9999, yw: .nan, zw: .infinity)
        let clamped = raw.clamped()
        #expect(clamped.isEnabled == true)
        #expect(clamped.foldAngle == Slice4D.angleRange.upperBound)
        #expect(clamped.sliceW == Slice4D.sliceWRange.lowerBound)
        #expect(clamped.centreW == Slice4D.centreWRange.lowerBound)
        #expect(clamped.xw == Slice4D.angleRange.lowerBound)
        #expect(clamped.yw == 0)
        #expect(clamped.zw == 0)

        let nanCentre = Slice4D(centreW: .nan).clamped()
        #expect(nanCentre.centreW == 0.5)
    }

    @Test(.tags(.model)) func fullTurnAnglesMatchZeroBitForBitInUniforms() {
        var zero = Fractal()
        zero.slice4D = Slice4D(isEnabled: true, foldAngle: 0, sliceW: 0.2, centreW: 0.7, xw: 0, yw: 0, zw: 0)
        var oneTurn = zero
        oneTurn.slice4D.foldAngle = 360
        oneTurn.slice4D.xw = 360
        oneTurn.slice4D.yw = -360
        oneTurn.slice4D.zw = 720

        #expect(oneTurn.slice4D.sliceRotationMatrix == matrix_identity_double4x4)
        let u0 = FractalUniforms(zero)
        let u1 = FractalUniforms(oneTurn)
        #expect(u0.sliceRotation4D == u1.sliceRotation4D)
        #expect(u0.sliceParams4D == u1.sliceParams4D)
    }

    @Test(.tags(.model)) func reset4DSliceRestoresDefaultsOnly() {
        var fractal = Fractal()
        fractal.foldSmoothness = 0.25
        fractal.cutout.kind = .slice
        fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 90, sliceW: 0.4, centreW: 1.1, xw: 30, yw: 60, zw: 90)

        let reset = fractal.withDefaults(.slice4D)
        #expect(reset.slice4D == Slice4D())
        #expect(reset.foldSmoothness == 0.25)
        #expect(reset.cutout.kind == .slice)
    }

    @Test(.tags(.model)) func mutationLeaves3DScenesAloneAndNudgesActive4DSlices() {
        let threeD = SceneModel()
        for strength in Mutation.Strength.allCases {
            for seed: UInt64 in 1...8 {
                let mutated = Mutation.apply(.shape, strength: strength, to: threeD, seed: seed)
                #expect(mutated.fractal.slice4D == threeD.fractal.slice4D)
            }
        }

        let strengthFactors: [(Mutation.Strength, Double)] = [(.gentle, 0.35), (.medium, 0.75), (.wild, 1.5)]
        var fourD = SceneModel()
        fourD.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 90, sliceW: 0.2, centreW: 0.6,
                                        xw: 15, yw: -10, zw: 20)
        let base = fourD.fractal.slice4D
        for (strength, k) in strengthFactors {
            var foldChanged = false, sliceWChanged = false, centreWChanged = false
            var xwChanged = false, ywChanged = false, zwChanged = false
            for seed: UInt64 in 1...16 {
                let s = Mutation.apply(.shape, strength: strength, to: fourD, seed: seed).fractal.slice4D
                #expect(s.isEnabled == true)
                #expect(Slice4D.angleRange.contains(s.foldAngle))
                #expect(abs(s.foldAngle - base.foldAngle) <= 45 * k + 1e-9,
                        "\(strength) seed \(seed): foldAngle moved by \(abs(s.foldAngle - base.foldAngle))")
                #expect((-1.5...1.5).contains(s.sliceW), "\(strength) seed \(seed): sliceW \(s.sliceW) outside band")
                #expect(abs(s.sliceW - base.sliceW) <= 0.35 * k + 1e-9)
                #expect((0...1.5).contains(s.centreW), "\(strength) seed \(seed): centreW \(s.centreW) outside band")
                #expect(abs(s.centreW - base.centreW) <= 0.25 * k + 1e-9)
                if s.foldAngle != base.foldAngle { foldChanged = true }
                if s.sliceW != base.sliceW { sliceWChanged = true }
                if s.centreW != base.centreW { centreWChanged = true }

                if strength == .gentle {
                    #expect(s.xw == base.xw && s.yw == base.yw && s.zw == base.zw)
                } else {
                    for (got, orig) in [(s.xw, base.xw), (s.yw, base.yw), (s.zw, base.zw)] {
                        #expect(Slice4D.angleRange.contains(got))
                        #expect(abs(got - orig) <= 25 * k + 1e-9)
                    }
                    if s.xw != base.xw { xwChanged = true }
                    if s.yw != base.yw { ywChanged = true }
                    if s.zw != base.zw { zwChanged = true }
                }
            }
            #expect(foldChanged && sliceWChanged && centreWChanged,
                    "\(strength): expected foldAngle, sliceW, and centreW to vary across 16 seeds")
            if strength != .gentle {
                #expect(xwChanged && ywChanged && zwChanged,
                        "\(strength): expected 4D tilt angles to vary across 16 seeds")
            }
        }
    }

    // MARK: Blending & Swap symmetry

    @Test(.tags(.model)) func anglesBlendStraightForSeamlessLoopsAndSwapSymmetrically() {
        var a = Fractal()
        a.slice4D = Slice4D(isEnabled: true, foldAngle: 0, sliceW: -0.4, centreW: 0.5, xw: 0, yw: 30, zw: 0)
        var b = Fractal()
        b.slice4D = Slice4D(isEnabled: true, foldAngle: 360, sliceW: 0.6, centreW: 1.3, xw: 360, yw: 390, zw: 720)

        // Two keys (0° → 360°) sweep straight through 180° at halfway instead of standing still.
        let half = Fractal.blend(a, b, 0.5).slice4D
        #expect(half.isEnabled == true)
        #expect(abs(half.foldAngle - 180) < 1e-12)
        #expect(abs(half.xw - 180) < 1e-12)
        #expect(abs(half.yw - 210) < 1e-12)
        #expect(abs(half.zw - 360) < 1e-12)
        #expect(abs(half.sliceW - 0.1) < 1e-12)
        #expect(abs(half.centreW - 0.9) < 1e-12)

        for t in [0.25, 0.4, 0.75] {
            let forward = Fractal.blend(a, b, t).slice4D
            let swapped = Fractal.blend(b, a, 1 - t).slice4D
            #expect(forward.isEnabled == swapped.isEnabled)
            #expect(abs(forward.foldAngle - swapped.foldAngle) < 1e-12)
            #expect(abs(forward.sliceW - swapped.sliceW) < 1e-12)
            #expect(abs(forward.centreW - swapped.centreW) < 1e-12)
            #expect(abs(forward.xw - swapped.xw) < 1e-12)
            #expect(abs(forward.yw - swapped.yw) < 1e-12)
            #expect(abs(forward.zw - swapped.zw) < 1e-12)
        }
    }

    @Test(.tags(.model)) func threeDToFourDBlendsSmoothlyAndSwapsSymmetrically() {
        let a = Fractal()
        var b = Fractal()
        b.slice4D = Slice4D(isEnabled: true, foldAngle: 120, sliceW: 0.4, centreW: 0.8, xw: 40, yw: 80, zw: 120)

        #expect(Fractal.blend(a, b, 0).slice4D == a.slice4D)
        #expect(Fractal.blend(a, b, 1).slice4D == b.slice4D)

        for t in [0.25, 0.5, 0.75] {
            let forward = Fractal.blend(a, b, t).slice4D
            let swapped = Fractal.blend(b, a, 1 - t).slice4D
            #expect(forward.isEnabled == true && swapped.isEnabled == true)
            #expect(abs(forward.foldAngle - b.slice4D.foldAngle * t) < 1e-12)
            #expect(abs(forward.sliceW - b.slice4D.sliceW * t) < 1e-12)
            #expect(abs(forward.centreW - b.slice4D.centreW * t) < 1e-12)
            #expect(abs(forward.xw - b.slice4D.xw * t) < 1e-12)
            #expect(abs(forward.foldAngle - swapped.foldAngle) < 1e-12)
            #expect(abs(forward.centreW - swapped.centreW) < 1e-12)
        }
    }

    @Test(.tags(.model)) func bothOffBlendsStoredValuesWithoutEnabling() {
        var a = Fractal(), b = Fractal()
        a.slice4D = Slice4D(isEnabled: false, foldAngle: 20, sliceW: -0.5, centreW: 0.4, xw: 10, yw: 20, zw: 30)
        b.slice4D = Slice4D(isEnabled: false, foldAngle: 80, sliceW: 0.5, centreW: 1.0, xw: 50, yw: 60, zw: 70)
        let mid = Fractal.blend(a, b, 0.5).slice4D
        #expect(mid.isEnabled == false)
        #expect(abs(mid.foldAngle - 50) < 1e-12)
        #expect(abs(mid.sliceW - 0) < 1e-12)
        #expect(abs(mid.centreW - 0.7) < 1e-12)
        #expect(abs(mid.xw - 30) < 1e-12)
    }

    // MARK: GPU pipeline, bit-identity & 360° loop

    @MainActor
    @Test(.tags(.gpu)) func off4DUsesThreeDPipelineAndMatchesDefaultBitForBit() {
        let base = SceneModel()
        var offWithEditedValues = base
        offWithEditedValues.fractal.slice4D = Slice4D(isEnabled: false, foldAngle: 120, sliceW: 0.6,
                                                      centreW: 1.4, xw: 45, yw: 90, zw: 135)
        var active = base
        active.fractal.slice4D.isEnabled = true

        #expect(PipelineKey(for: base.fractal).slice4D == false)
        #expect(PipelineKey(for: offWithEditedValues.fractal).slice4D == false)
        #expect(PipelineKey(for: active.fractal).slice4D == true)

        let a = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 64, height: 48, samples: 8, scene: base, debugView: .shaded))
        let b = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 64, height: 48, samples: 8, scene: offWithEditedValues, debugView: .shaded))
        #expect(a.bytes == b.bytes)
    }

    @MainActor
    @Test(.tags(.gpu)) func unfoldLoopClosesBitIdenticallyAndStaysSolidAtEveryAngle() async {
        // A Split-planes shape too: no built-in preset has one, and in 4D it stays solid only
        // because every fold after the Unfold turn goes through all the planes, not the second
        // group alone (docs/features/shape.md, Decisions: outside review #3).
        var splitPlanes = SceneModel()
        splitPlanes.fractal = Fractal().withSymmetry(.octahedral, centreAt: .vertex)
        splitPlanes.fractal.iterations = 6
        splitPlanes.fractal.scale = 2.2
        splitPlanes.fractal.centre = [1, 1, 1]
        splitPlanes.fractal.foldsTwice = true
        splitPlanes.fractal.midFoldSplit = 3
        splitPlanes.fractal.rotateBetweenFolds = [20, -15, 10]
        let scenes: [(String, SceneModel)] = [("Default", SceneModel()), ("Split planes", splitPlanes)]
            + PresetLibrary.standard.builtInPresets().map { ($0.name, $0.scene) }
        #expect(scenes.count > 2, "expected built-in presets to load")

        // With the 4D slice on these scenes need about ten kernels between them, the slowest there
        // are to compile (48 s for one, on a build no run has compiled before). Rendering would
        // compile them one at a time on the main thread, where every other test waits: this test
        // alone held a full run up for about 50 s. So compile them first, side by side and off the
        // main thread. The angle doesn't pick the kernel, only whether the slice is on.
        await ReferenceImageTests.compileKernels(for: scenes.map { _, scene in
            var fractal = scene.fractal
            fractal.slice4D = Slice4D(isEnabled: true)
            return fractal
        })

        func render(angle: Double) -> PixelImage {
            var scene = SceneModel()
            scene.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: angle)
            return PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
                width: 64, height: 48, samples: 8, scene: scene, debugView: .shaded))
        }
        let img0 = render(angle: 0)
        let img60 = render(angle: 60)
        let img180 = render(angle: 180)
        let img240 = render(angle: 240)
        let img360 = render(angle: 360)

        #expect(img0.bytes == img360.bytes, "0° and 360° must match bit-for-bit for seamless video loops")
        #expect(ImageComparison(img0, img60).meanDifference > 3.0)
        #expect(ImageComparison(img60, img180).meanDifference > 3.0)
        #expect(ImageComparison(img180, img240).meanDifference > 3.0)
        #expect(ImageComparison(img0, img240).meanDifference > 3.0)

        // Solidity across every 30° of the 360° loop for the default scene and every built-in preset
        // (docs/features/shape.md). Ground is hidden so only fractal surface hits count; interior
        // cameras parked inside the bounding ball (like Bioluminescent Cavern) are pulled outside
        // the ball so the solidity check measures the shape rather than a wall sweeping past an
        // interior viewpoint.
        let width = 48, height = 36
        let pixelCount = width * height
        let minHitShare = 0.05
        func measureHits(_ scene: SceneModel) -> (hits: Int, inside: Int) {
            let rgba = ReferenceImageTests.renderer.renderAccumulation(
                width: width, height: height, samples: 1, scene: scene, debugView: .normals
            ).rgbaFloats()
            var hits = 0
            var inside = 0
            for pixel in 0..<pixelCount {
                let r = rgba[pixel * 4]
                let g = rgba[pixel * 4 + 1]
                let b = rgba[pixel * 4 + 2]
                if abs(r - 0.02) < 1e-4 && abs(g - 0.02) < 1e-4 && abs(b - 0.03) < 1e-4 {
                    continue
                }
                if abs(r - 0.25) < 1e-4 && abs(g) < 1e-4 && abs(b) < 1e-4 {
                    inside += 1
                    continue
                }
                hits += 1
            }
            return (hits, inside)
        }

        var failures: [String] = []
        for (name, base) in scenes {
            for step in 0..<12 {
                let angle = Double(step * 30)
                var scene = base
                scene.ground.isShown = false
                scene.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: angle)
                var measured = measureHits(scene)
                // If an interior camera (like Bioluminescent Cavern) is engulfed by the unfolding
                // wall at this angle, pull outside the bounding ball to verify the shape itself
                // stayed solid rather than collapsing to empty sky.
                if measured.inside > 0 {
                    let placedRadius = scene.fractal.estimatedBoundingRadius * scene.placement.size
                    scene.camera.target = scene.placement.position
                    scene.camera.distance = max(scene.camera.distance, placedRadius * 1.5)
                    measured = measureHits(scene)
                }
                let hitShare = Double(measured.hits) / Double(pixelCount)
                if hitShare < minHitShare || measured.inside > 0 {
                    failures.append("\(name) @ \(Int(angle))°: hitShare=\(String(format: "%.3f", hitShare)) (hits=\(measured.hits), inside=\(measured.inside))")
                }
            }
        }
        #expect(failures.isEmpty, "4D unfold lost solidity:\n\(failures.joined(separator: "\n"))")
    }

    @MainActor
    @Test(.tags(.gpu)) func smoothUnfoldLoopHasNoSeamAtZeroOr360() async {
        // Normals view is deterministic (zero Monte Carlo noise), so any discontinuity at 0°/360°
        // shows up immediately while continuous motion over 0.001° stays near zero.
        func scene(angle: Double) -> SceneModel {
            var scene = SceneModel()
            scene.fractal.foldSmoothness = 0.25
            scene.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: angle)
            return scene
        }
        await ReferenceImageTests.compileKernels(for: [scene(angle: 0).fractal])
        func render(angle: Double) -> PixelImage {
            PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
                width: 64, height: 48, samples: 1, scene: scene(angle: angle), debugView: .normals))
        }
        let img0 = render(angle: 0)
        let imgTiny = render(angle: 0.001)
        let imgNearEnd = render(angle: 359.999)
        let img360 = render(angle: 360)

        #expect(img0.bytes == img360.bytes)
        #expect(ImageComparison(img0, imgTiny).meanDifference < 0.25,
                "smooth 4D Unfold should not jump at 0° → 0.001°")
        #expect(ImageComparison(img360, imgNearEnd).meanDifference < 0.25,
                "smooth 4D Unfold should not jump at 359.999° → 360°")
    }

    @MainActor
    @Test(.tags(.gpu)) func slice4DCombinesCleanlyWithSmoothnessCutoutAndEmissiveGeode() async throws {
        let base = PresetStudioSheets.obsidianGeodeCandidates()[1].1
        try #require(base.material.hasActiveEmission)
        var combined = base
        combined.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 120, sliceW: 0.15, centreW: 0.7, xw: 25)
        combined.fractal.foldSmoothness = 0.15
        combined.fractal.cutout = Cutout(kind: .slice, azimuth: -126, elevation: 22, offset: 0.1)

        // All three optional pipeline constants must be active together.
        let key = PipelineKey(for: combined.fractal)
        #expect(key.slice4D == true && key.smoothFolds == true && key.cutout == true)

        var without4D = combined; without4D.fractal.slice4D.isEnabled = false
        var withoutSmooth = combined; withoutSmooth.fractal.foldSmoothness = 0
        var withoutCutout = combined; withoutCutout.fractal.cutout.kind = .off
        // Five kernels, three of them 4D.
        await ReferenceImageTests.compileKernels(for: [base, combined, without4D, withoutSmooth, withoutCutout].map(\.fractal))

        let accum = ReferenceImageTests.renderer.renderAccumulation(
            width: 80, height: 60, samples: 8, scene: combined, debugView: .shaded)
        let nonFinite = accum.rgbaFloats().count { !$0.isFinite }
        #expect(nonFinite == 0, "\(nonFinite) non-finite floats in 4D + smooth + cutout geode render")

        func renderShaded(_ scene: SceneModel) -> PixelImage {
            PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
                width: 80, height: 60, samples: 8, scene: scene, debugView: .shaded))
        }
        let baseImg = renderShaded(base)
        let combinedImg = PixelImage(texture: ReferenceImageTests.renderer.presentOffscreen(
            accum, samples: 8, scene: combined, debugView: .shaded))

        // Removing any one of the three features must visibly change the render, proving all three
        // actively combine rather than overriding or cancelling one another.
        #expect(ImageComparison(baseImg, combinedImg).meanDifference > 4.0)
        #expect(ImageComparison(combinedImg, renderShaded(without4D)).meanDifference > 2.0,
                "4D slice had no visible effect when combined with smoothness and cutout")
        #expect(ImageComparison(combinedImg, renderShaded(withoutSmooth)).meanDifference > 1.0,
                "smooth folding had no visible effect when combined with 4D slice and cutout")
        #expect(ImageComparison(combinedImg, renderShaded(withoutCutout)).meanDifference > 2.0,
                "cutout had no visible effect when combined with 4D slice and smoothness")

        // The combined geode remains solid (not empty sky or camera-inside) and preserves emissive glow.
        var noGround = combined
        noGround.ground.isShown = false
        let normals = ReferenceImageTests.renderer.renderAccumulation(
            width: 48, height: 36, samples: 1, scene: noGround, debugView: .normals
        ).rgbaFloats()
        var hits = 0, inside = 0
        for pixel in 0..<(48 * 36) {
            let r = normals[pixel * 4], g = normals[pixel * 4 + 1], b = normals[pixel * 4 + 2]
            if abs(r - 0.02) < 1e-4 && abs(g - 0.02) < 1e-4 && abs(b - 0.03) < 1e-4 { continue }
            if abs(r - 0.25) < 1e-4 && abs(g) < 1e-4 && abs(b) < 1e-4 { inside += 1; continue }
            hits += 1
        }
        #expect(inside == 0 && Double(hits) / Double(48 * 36) >= 0.05,
                "combined geode lost solidity (hits=\(hits), inside=\(inside))")

        var darkCombined = combined
        darkCombined.lighting.sunBrightness = 0
        darkCombined.lighting.skyBrightness = 0
        darkCombined.lighting.lights = []
        let darkBrightness = ReferenceImageTests.renderer.renderAccumulation(
            width: 80, height: 60, samples: 8, scene: darkCombined, debugView: .shaded
        ).averageBrightness(samples: 8)
        let brightEmissive = darkBrightness.count { $0 > 0.1 }
        #expect(brightEmissive > 10, "expected emissive glow to survive 4D + smooth + cutout (got \(brightEmissive) bright pixels)")
    }

    /// Guards the documented 3D↔4D boundary on the default scene (sharp folds covering the full
    /// symmetry with `centre` inside the folded wedge): 4D at all zeros matches 3D in Normals view,
    /// and a tiny step into a 4D blend (`t = 1e-4`) stays continuous with no 3D-end jump.
    /// (Scenes with under-passed `foldPasses`, an outside-wedge `centre`, `foldSmoothness > 0` or
    /// Split planes step at the 3D boundary: `docs/features/shape.md`, Known limits.)
    @MainActor
    @Test(.tags(.gpu)) func threeDAndZeroedFourDMatchOnDefaultScene() async throws {
        func renderNormals(_ scene: SceneModel) -> PixelImage {
            PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
                width: 96, height: 72, samples: 1, scene: scene, debugView: .normals))
        }

        let threeD = SceneModel()
        var fourDZero = threeD
        fourDZero.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 0, sliceW: 0, centreW: 0,
                                            xw: 0, yw: 0, zw: 0)
        var fourDActive = threeD
        fourDActive.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 90, sliceW: 0.15,
                                              centreW: 0.5, xw: 25, yw: 0, zw: 0)
        var hybridScene = SceneModel()
        hybridScene.fractal.schedule = IterationSchedule(
            isEnabled: true, startIteration: 3, fold: .octahedral,
            scale: 2.6, centre: [1, 1, 1], mengerFold: true
        )
        var hybrid4D = hybridScene
        hybrid4D.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 0, sliceW: 0, centreW: 0)
        await ReferenceImageTests.compileKernels(for: [fourDZero, hybridScene, hybrid4D].map(\.fractal))

        let img3D = renderNormals(threeD)
        let img4DZero = renderNormals(fourDZero)
        let imgNear0 = renderNormals(SceneModel.blend(threeD, fourDActive, 1e-4))

        let zeroDiff = ImageComparison(img3D, img4DZero)
        #expect(zeroDiff.meanDifference == 0,
                "Default scene 3D vs 4D-at-all-zeros differed (meanDiff=\(zeroDiff.meanDifference))")

        let startStep = ImageComparison(img3D, imgNear0)
        #expect(startStep.meanDifference < 0.5,
                "Default scene jumped at 3D end (t=0→1e-4: meanDiff=\(startStep.meanDifference))")

        // Also guard 3D↔4D-at-zero parity for Step 59's Menger fold and Hybrid Schedule.
        var menger3D = Fractal().withSymmetry(.octahedral, centreAt: .vertex)
        menger3D.iterations = 6
        menger3D.scale = 3
        menger3D.centre = [1, 1, 1]
        menger3D.shape.size = 0.5
        menger3D.mengerFold = true
        var menger4D = menger3D
        menger4D.slice4D = Slice4D(isEnabled: true, foldAngle: 0, sliceW: 0, centreW: 0)
        let gpu = try TestGPU()
        // `extendedStackCheck` evaluates `distanceEstimate()` at 4,096 points scaled by
        // `boundingRadius()`; with `shape.size = 0.5`, 3D and 4D share the exact same radius.
        let d3 = try ExtendedStackTests.estimates(for: menger3D, key: PipelineKey(for: menger3D), gpu)
        let d4 = try ExtendedStackTests.estimates(for: menger4D, key: PipelineKey(for: menger4D), gpu)
        let maxDiff = zip(d3, d4).map { abs($0 - $1) }.max() ?? 0
        #expect(maxDiff < 1e-5, "Menger fold 3D vs 4D-at-all-zeros DE differed (maxDiff=\(maxDiff))")

        #expect(ImageComparison(renderNormals(hybridScene), renderNormals(hybrid4D)).meanDifference == 0,
                "Hybrid Schedule 3D vs 4D-at-all-zeros differed")
    }
}
