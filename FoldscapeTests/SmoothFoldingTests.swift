import Foundation
import Testing
@testable import Foldscape

/// Smooth folding (step 53): optional C² mirror crease rounding on `Fractal.foldSmoothness`.
/// Guards loading defaults, clamping, Mixer/Timeline blending, GPU rendering differences, and
/// finite output across the full allowed range.
struct SmoothFoldingTests {
    @Test func missingFoldSmoothnessDefaultsToZero() throws {
        let data = Data(#"{"iterations": 8, "scale": 2.0}"#.utf8)
        let decoded = try JSONDecoder().decode(Fractal.self, from: data)
        #expect(decoded.foldSmoothness == 0)
    }

    @Test func clampingKeepsFoldSmoothnessInRange() {
        var negative = Fractal()
        negative.foldSmoothness = -0.5
        #expect(negative.clamped().foldSmoothness == 0)

        var huge = Fractal()
        huge.foldSmoothness = 99
        #expect(huge.clamped().foldSmoothness == Fractal.foldSmoothnessRange.upperBound)

        var nan = Fractal()
        nan.foldSmoothness = .nan
        #expect(nan.clamped().foldSmoothness == 0)
    }

    @Test func blendingInterpolatesSmoothnessSmoothly() {
        let sharp = Fractal()
        var smooth = Fractal()
        smooth.foldSmoothness = 0.4
        let mid = Fractal.blend(sharp, smooth, 0.5)
        #expect(abs(mid.foldSmoothness - 0.2) < 1e-12)
        #expect(Fractal.blend(sharp, smooth, 0).foldSmoothness == 0)
        #expect(Fractal.blend(sharp, smooth, 1).foldSmoothness == 0.4)
    }

    @Test func resetFractalRestoresFoldSmoothnessToZero() {
        var fractal = Fractal()
        fractal.foldSmoothness = 0.35
        fractal.boxFold = true
        let reset = fractal.withDefaults(.fractal)
        #expect(reset.foldSmoothness == 0)
        #expect(reset.boxFold == true)
    }

    @MainActor
    @Test func smoothFoldingVisiblyRoundsShapeAndStaysFinite() {
        let sharp = SceneModel()
        var smooth = sharp
        smooth.fractal.foldSmoothness = 0.2
        var extreme = sharp
        extreme.fractal.foldSmoothness = Fractal.foldSmoothnessRange.upperBound

        let sharpImage = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 16, scene: sharp, debugView: .shaded))
        let smoothImage = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: 96, height: 64, samples: 16, scene: smooth, debugView: .shaded))
        let diff = ImageComparison(sharpImage, smoothImage)
        #expect(diff.meanDifference > 3.0, "expected smooth folding to visibly change the default shape (mean diff \(diff.meanDifference))")

        let extremeValues = ReferenceImageTests.renderer.renderAccumulation(
            width: 64, height: 64, samples: 4, scene: extreme, debugView: .shaded
        ).rgbaFloats()
        let nonFinite = extremeValues.count { !$0.isFinite }
        #expect(nonFinite == 0, "\(nonFinite) non-finite floats at max foldSmoothness")
    }
}
