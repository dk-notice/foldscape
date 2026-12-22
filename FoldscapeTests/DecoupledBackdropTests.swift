import Foundation
import Metal
import simd
import Testing
@testable import Foldscape

/// Step 65a: decoupled backdrop vs. sky illumination and the global Emissive Multiplier master
/// control — model blending, moods/solo, and GPU path-tracing behavior.
@MainActor
struct DecoupledBackdropTests {
    private static let renderer = Renderer(cacheDirectory: nil)
    private static let width = 32
    private static let height = 32
    private static let yaws = (a: 0.0, b: 0.0, mix: 0.0)

    /// A bare matte white box at the origin with sun off, used to isolate sky illumination,
    /// backdrop visibility, fog, and surface emission on the GPU.
    private static func bareWhiteBoxScene() -> SceneModel {
        var scene = SceneModel.reference
        scene.fractal.iterations = 0
        scene.fractal.shape = BaseShape(kind: .box, size: 0.7)
        scene.camera = OrbitCamera(target: .zero, distance: 3.0, yaw: 0, pitch: 0, fieldOfView: 45)
        scene.material = Material()
        scene.material.gradientAmount = 0
        scene.material.foldAmount = 0
        scene.material.slopeAmount = 0
        scene.material.dark = [1, 1, 1]
        scene.material.light = [1, 1, 1]
        scene.lighting.sunBrightness = 0
        scene.lighting.haloStrength = 0
        scene.lighting.lights = []
        scene.lighting.bounces = 2
        return scene
    }

    private static func pixelMean(_ floats: [Float], x: Int, y: Int, samples: Int) -> SIMD3<Float> {
        let offset = 4 * (y * width + x)
        let scale = 1.0 / Float(samples)
        return SIMD3(floats[offset] * scale, floats[offset + 1] * scale, floats[offset + 2] * scale)
    }

    // MARK: Model

    /// Blending between a sky-coupled scene and a separate-backdrop scene starts from the sky
    /// end's visible sky so the backdrop never pops, and stays symmetric under Swap A and B.
    @Test(.tags(.model)) func oneSidedSeparateBackdropBlendsSmoothlyAndSymmetrically() {
        var a = Lighting()
        a.skyBrightness = 1.2
        a.skyHorizon = [0.2, 0.4, 0.8]
        a.skyZenith = [0.1, 0.2, 0.6]
        a.separateBackground = false

        var b = a
        b.separateBackground = true
        b.backgroundBrightness = 0.0
        b.backgroundHorizon = [0, 0, 0]
        b.backgroundZenith = [0, 0, 0]

        let nearA = Lighting.blend(a, b, 0.001, cameraYaws: Self.yaws)
        #expect(nearA.separateBackground)
        #expect(abs(nearA.backgroundBrightness - a.skyBrightness) < 0.01)
        #expect(simd_distance(nearA.backgroundHorizon, a.skyHorizon) < 0.01)

        let midAB = Lighting.blend(a, b, 0.3, cameraYaws: Self.yaws)
        let midBA = Lighting.blend(b, a, 0.7, cameraYaws: Self.yaws)
        #expect(midAB.separateBackground == midBA.separateBackground)
        #expect(abs(midAB.backgroundBrightness - midBA.backgroundBrightness) < 1e-12)
        #expect(simd_distance(midAB.backgroundHorizon, midBA.backgroundHorizon) < 1e-12)
        #expect(simd_distance(midAB.backgroundZenith, midBA.backgroundZenith) < 1e-12)
    }

    /// Applying a LightingMood turns Separate backdrop off; turning it on unmatches the mood;
    /// Solo zeros both backdrop brightness and surface emission.
    @Test(.tags(.model)) func moodsClearSeparateBackdropAndSoloMutesBackdropAndEmission() {
        var lighting = Lighting().applying(.goldenHour)
        #expect(lighting.matches(.goldenHour))
        lighting.separateBackground = true
        #expect(!lighting.matches(.goldenHour))

        let reapplied = lighting.applying(.goldenHour)
        #expect(!reapplied.separateBackground)
        #expect(reapplied.matches(.goldenHour))

        lighting.backgroundBrightness = 2.0
        lighting.emissiveMultiplier = 3.0
        let solo = lighting.soloed(.sun)
        #expect(solo.backgroundBrightness == 0)
        #expect(solo.emissiveMultiplier == 0)
    }

    // MARK: GPU

    /// Camera rays see the decoupled backdrop while bounced rays lighting the subject always see
    /// the sky: changing the backdrop from pure black to bright red leaves the blue-sky-lit subject
    /// unchanged.
    @Test(.tags(.gpu)) func separateBackdropDecouplesBackgroundFromSkyIllumination() {
        let samples = 16
        var blackBackdrop = Self.bareWhiteBoxScene()
        blackBackdrop.lighting.skyBrightness = 1.5
        blackBackdrop.lighting.skyHorizon = [0.1, 0.3, 1.0]
        blackBackdrop.lighting.skyZenith = [0.1, 0.3, 1.0]
        blackBackdrop.lighting.separateBackground = true
        blackBackdrop.lighting.backgroundBrightness = 0
        blackBackdrop.lighting.backgroundHorizon = [0, 0, 0]
        blackBackdrop.lighting.backgroundZenith = [0, 0, 0]

        var redBackdrop = blackBackdrop
        redBackdrop.lighting.backgroundBrightness = 2.0
        redBackdrop.lighting.backgroundHorizon = [1, 0, 0]
        redBackdrop.lighting.backgroundZenith = [1, 0, 0]

        let blackFloats = Self.renderer.renderAccumulation(width: Self.width, height: Self.height,
                                                           samples: samples, scene: blackBackdrop,
                                                           debugView: .shaded).rgbaFloats()
        let redFloats = Self.renderer.renderAccumulation(width: Self.width, height: Self.height,
                                                         samples: samples, scene: redBackdrop,
                                                         debugView: .shaded).rgbaFloats()

        let blackCorner = Self.pixelMean(blackFloats, x: 1, y: 1, samples: samples)
        let redCorner = Self.pixelMean(redFloats, x: 1, y: 1, samples: samples)
        #expect(blackCorner.x < 1e-4 && blackCorner.y < 1e-4 && blackCorner.z < 1e-4,
                "black backdrop corner should be 0, got \(blackCorner)")
        #expect(redCorner.x > 1.9 && redCorner.y < 1e-4 && redCorner.z < 1e-4,
                "red backdrop corner should be ~2 red, got \(redCorner)")

        let blackCenter = Self.pixelMean(blackFloats, x: Self.width / 2, y: Self.height / 2, samples: samples)
        let redCenter = Self.pixelMean(redFloats, x: Self.width / 2, y: Self.height / 2, samples: samples)
        #expect(blackCenter.z > 0.4 && blackCenter.z > blackCenter.x * 2,
                "subject should be lit by the blue sky even on a black backdrop, got \(blackCenter)")
        #expect(simd_distance(blackCenter, redCenter) < 1e-4,
                "changing the separate backdrop must not tint the subject: \(blackCenter) vs \(redCenter)")
    }

    /// Distance fog blends into the visible decoupled backdrop so distant surfaces melt into it.
    @Test(.tags(.gpu)) func fogBlendsIntoSeparateBackdrop() {
        let samples = 4
        var scene = Self.bareWhiteBoxScene()
        scene.lighting.skyBrightness = 0
        scene.lighting.separateBackground = true
        scene.lighting.backgroundBrightness = 1.0
        scene.lighting.backgroundHorizon = [0, 1, 0]
        scene.lighting.backgroundZenith = [0, 1, 0]
        scene.lighting.fog = Fog(isShown: true, distance: 2.0, hug: 0, amount: 1)

        let floats = Self.renderer.renderAccumulation(width: Self.width, height: Self.height,
                                                      samples: samples, scene: scene,
                                                      debugView: .shaded).rgbaFloats()
        let center = Self.pixelMean(floats, x: Self.width / 2, y: Self.height / 2, samples: samples)
        #expect(center.y > 0.4 && center.x < 1e-4 && center.z < 1e-4,
                "fog over a dark subject with a green backdrop should add green haze, got \(center)")
    }

    /// Emissive multiplier scales emitted surface light linearly and mutes all emission at 0.
    @Test(.tags(.gpu)) func emissiveMultiplierScalesEmissionAndMutesAtZero() {
        let samples = 4
        var base = Self.bareWhiteBoxScene()
        base.lighting.skyBrightness = 0
        base.lighting.bounces = 1
        base.material.gradientAmount = 1
        base.material.gradientColours = Array(repeating: [1, 0.5, 0.25], count: Material.gradientColourCount)
        base.material.gradientEmissions = Array(repeating: 1.0, count: Material.gradientColourCount)

        var muted = base
        muted.lighting.emissiveMultiplier = 0
        var doubled = base
        doubled.lighting.emissiveMultiplier = 2

        let c0 = Self.pixelMean(
            Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: samples,
                                             scene: muted, debugView: .shaded).rgbaFloats(),
            x: Self.width / 2, y: Self.height / 2, samples: samples)
        let c1 = Self.pixelMean(
            Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: samples,
                                             scene: base, debugView: .shaded).rgbaFloats(),
            x: Self.width / 2, y: Self.height / 2, samples: samples)
        let c2 = Self.pixelMean(
            Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: samples,
                                             scene: doubled, debugView: .shaded).rgbaFloats(),
            x: Self.width / 2, y: Self.height / 2, samples: samples)

        #expect(c0.x < 1e-4 && c0.y < 1e-4 && c0.z < 1e-4, "emissiveMultiplier 0 should mute emission, got \(c0)")
        #expect(c1.x > 0.8 && c1.y > 0.4, "base emission should light the center, got \(c1)")
        #expect(simd_distance(c2, c1 * 2) < 1e-3, "emissiveMultiplier 2 should double emission: \(c2) vs \(c1 * 2)")
    }
}
