import Foundation
import simd
import Testing
@testable import Foldscape

/// 4D KIFS slice animations (step 55): optional 4th coordinate `w`, 4D mirror folds, symmetric
/// `(u, w)` unfold angle, and 4D hyperplane slice tilt (`Fractal.slice4D`).
/// Guards decoding defaults, clamping, 0°/360° loop closure, Reset isolation, Mutation preservation,
/// Swap-symmetric straight-angle and 3D↔4D blending, pipeline gating, bit-identity when off, and
/// GPU rendering across a full 360° loop and combined with Smoothness + Cutout.
struct Slice4DTests {
    // MARK: Model & helpers

    @Test func missingSlice4DDecodesAsOff() throws {
        let missing = try JSONDecoder().decode(Fractal.self, from: Data(#"{"iterations": 8, "scale": 2.0}"#.utf8))
        #expect(missing.slice4D == Slice4D())
        #expect(missing.slice4D.isEnabled == false)
        #expect(missing.slice4D.centreW == 0.5)
    }

    @Test func clampingBoundsRangesAndHandlesNaN() {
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

        // Crossfade blendAmount normalization.
        #expect(Slice4D(isEnabled: false, blendAmount: 0.5).clamped().blendAmount == nil)
        #expect(Slice4D(isEnabled: true, blendAmount: 0).clamped() == Slice4D(isEnabled: false))
        #expect(Slice4D(isEnabled: true, blendAmount: -0.2).clamped().isEnabled == false)
        #expect(Slice4D(isEnabled: true, blendAmount: 1.0).clamped().blendAmount == nil)
        #expect(Slice4D(isEnabled: true, blendAmount: 1.5).clamped().blendAmount == nil)
        #expect(Slice4D(isEnabled: true, blendAmount: .nan).clamped().blendAmount == nil)
        #expect(Slice4D(isEnabled: true, blendAmount: 0.35).clamped().blendAmount == 0.35)
    }

    @Test func fullTurnAnglesMatchZeroBitForBitInUniforms() {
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

    @Test func reset4DSliceRestoresDefaultsOnly() {
        var fractal = Fractal()
        fractal.foldSmoothness = 0.25
        fractal.cutout.kind = .slice
        fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 90, sliceW: 0.4, centreW: 1.1, xw: 30, yw: 60, zw: 90)

        let reset = fractal.withDefaults(.slice4D)
        #expect(reset.slice4D == Slice4D())
        #expect(reset.foldSmoothness == 0.25)
        #expect(reset.cutout.kind == .slice)
    }

    @Test func mutationLeaves3DScenesAloneAndNudgesActive4DSlices() {
        let threeD = SceneModel()
        for strength in Mutation.Strength.allCases {
            for seed: UInt64 in 1...8 {
                let mutated = Mutation.apply(.shape, strength: strength, to: threeD, seed: seed)
                #expect(mutated.fractal.slice4D == threeD.fractal.slice4D)
            }
        }

        var fourD = SceneModel()
        fourD.fractal.slice4D.isEnabled = true
        let mutatedGentle = Mutation.apply(.shape, strength: .gentle, to: fourD, seed: 42)
        #expect(mutatedGentle.fractal.slice4D.isEnabled == true)
        #expect(mutatedGentle.fractal.slice4D != fourD.fractal.slice4D)
        #expect(mutatedGentle.fractal.slice4D.xw == 0 && mutatedGentle.fractal.slice4D.yw == 0 && mutatedGentle.fractal.slice4D.zw == 0)

        let mutatedMedium = Mutation.apply(.shape, strength: .medium, to: fourD, seed: 42)
        #expect(mutatedMedium.fractal.slice4D.isEnabled == true)
        #expect(mutatedMedium.fractal.slice4D.xw != 0 || mutatedMedium.fractal.slice4D.yw != 0 || mutatedMedium.fractal.slice4D.zw != 0)
    }

    // MARK: Blending & Swap symmetry

    @Test func anglesBlendStraightForSeamlessLoopsAndSwapSymmetrically() {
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

    @Test func threeDToFourDBlendsSmoothlyAndSwapsSymmetrically() {
        let a = Fractal()
        var b = Fractal()
        b.slice4D = Slice4D(isEnabled: true, foldAngle: 120, sliceW: 0.4, centreW: 0.8, xw: 40, yw: 80, zw: 120)

        #expect(Fractal.blend(a, b, 0).slice4D == a.slice4D)
        #expect(Fractal.blend(a, b, 1).slice4D == b.slice4D)

        for t in [0.25, 0.5, 0.75] {
            let forward = Fractal.blend(a, b, t).slice4D
            let swapped = Fractal.blend(b, a, 1 - t).slice4D
            #expect(forward.isEnabled == true && swapped.isEnabled == true)
            #expect(abs((forward.blendAmount ?? -1) - t) < 1e-12)
            #expect(abs((swapped.blendAmount ?? -1) - t) < 1e-12)
            #expect(abs(forward.foldAngle - b.slice4D.foldAngle * t) < 1e-12)
            #expect(abs(forward.sliceW - b.slice4D.sliceW * t) < 1e-12)
            #expect(abs(forward.centreW - b.slice4D.centreW * t) < 1e-12)
            #expect(abs(forward.xw - b.slice4D.xw * t) < 1e-12)
            #expect(abs(forward.foldAngle - swapped.foldAngle) < 1e-12)
            #expect(abs(forward.centreW - swapped.centreW) < 1e-12)
        }
    }

    @Test func bothOffBlendsStoredValuesWithoutEnabling() {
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
    @Test func off4DUsesThreeDPipelineAndMatchesDefaultBitForBit() {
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
    @Test func unfoldLoopClosesBitIdenticallyAndStaysSolidAtEveryAngle() {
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
    }

    @MainActor
    @Test func smoothUnfoldLoopHasNoSeamAtZeroOr360() {
        // Normals view is deterministic (zero Monte Carlo noise), so any discontinuity at 0°/360°
        // shows up immediately while continuous motion over 0.001° stays near zero.
        func render(angle: Double) -> PixelImage {
            var scene = SceneModel()
            scene.fractal.foldSmoothness = 0.25
            scene.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: angle)
            return PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
                width: 64, height: 48, samples: 1, scene: scene, debugView: .normals))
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
    @Test func slice4DCombinesCleanlyWithSmoothnessCutoutAndEmissiveGeode() throws {
        var geode = try SceneModel.builtInPreset("Obsidian Geode")
        let baseImg = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 80, height: 60, samples: 8, scene: geode, debugView: .shaded))

        geode.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 120, sliceW: 0.15, centreW: 0.7, xw: 25)
        geode.fractal.foldSmoothness = 0.15
        geode.fractal.cutout = Cutout(kind: .slice, azimuth: -126, elevation: 22, offset: 0.1)

        let accum = ReferenceImageTests.renderer.renderAccumulation(
            width: 80, height: 60, samples: 8, scene: geode, debugView: .shaded)
        let nonFinite = accum.rgbaFloats().count { !$0.isFinite }
        #expect(nonFinite == 0, "\(nonFinite) non-finite floats in 4D + smooth + cutout geode render")

        let img = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 80, height: 60, samples: 8, scene: geode, debugView: .shaded))
        #expect(ImageComparison(baseImg, img).meanDifference > 4.0)
    }

    /// Review item 14: mixing a 3D scene (`slice4D` off) into a 4D scene (`slice4D` on) must be
    /// continuous at both ends (`t = 0 → 0.001` and `t = 0.999 → 1`) with no jump for:
    /// (a) the default scene,
    /// (b) a scene with `foldPasses` below what its planes need,
    /// (c) a scene with `centre` outside the folded wedge, and
    /// (d) a scene with smooth folding active.
    @MainActor
    @Test func threeDToFourDMixHasNoJumpAtEitherEnd() {
        let defaultScene = SceneModel()

        var underPassed = SceneModel()
        underPassed.fractal.foldPasses = 1

        var outsideWedge = SceneModel()
        outsideWedge.camera.distance = 2.0
        outsideWedge.fractal.iterations = 8
        outsideWedge.fractal.scale = 1.08
        outsideWedge.fractal.shape.size = 0.8
        outsideWedge.fractal.centre = SIMD3(-0.8, -0.4, -0.5)

        var smoothFolds = SceneModel()
        smoothFolds.fractal.foldSmoothness = 0.25

        let cases: [(label: String, scene: SceneModel)] = [
            ("(a) Default scene", defaultScene),
            ("(b) Under-passed folds (foldPasses = 1)", underPassed),
            ("(c) Centre outside wedge", outsideWedge),
            ("(d) Smooth folding (foldSmoothness = 0.25)", smoothFolds),
        ]

        func renderNormals(_ scene: SceneModel) -> PixelImage {
            PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
                width: 96, height: 72, samples: 1, scene: scene, debugView: .normals))
        }

        for item in cases {
            var threeD = item.scene
            threeD.fractal.slice4D.isEnabled = false
            var fourD = item.scene
            fourD.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 90, sliceW: 0.15,
                                            centreW: 0.5, xw: 25, yw: 0, zw: 0)

            let at0 = renderNormals(SceneModel.blend(threeD, fourD, 0))
            let near0 = renderNormals(SceneModel.blend(threeD, fourD, 1e-4))
            let mid = SceneModel.blend(threeD, fourD, 0.5)
            let near1 = renderNormals(SceneModel.blend(threeD, fourD, 1 - 1e-4))
            let at1 = renderNormals(SceneModel.blend(threeD, fourD, 1))

            let startJump = ImageComparison(near0, at0)
            let endJump = ImageComparison(near1, at1)
            #expect(startJump.meanDifference < 0.5,
                    "\(item.label) jumped at 3D end (t=0→1e-4: meanDiff=\(startJump.meanDifference), noticeable=\(startJump.noticeableShare * 100)%)")
            #expect(endJump.meanDifference < 0.5,
                    "\(item.label) jumped at 4D end (t=1-1e-4→1: meanDiff=\(endJump.meanDifference), noticeable=\(endJump.noticeableShare * 100)%)")

            // Mid-crossfade shaded render produces finite pixels (colourSources blend works cleanly too).
            let accum = ReferenceImageTests.renderer.renderAccumulation(
                width: 48, height: 36, samples: 4, scene: mid, debugView: .shaded)
            let nonFinite = accum.rgbaFloats().count { !$0.isFinite }
            #expect(nonFinite == 0, "\(item.label) mid-blend produced \(nonFinite) non-finite floats")
        }
    }
}
