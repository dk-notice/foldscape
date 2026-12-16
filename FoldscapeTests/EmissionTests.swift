import Foundation
import Testing
@testable import Foldscape

/// Emissive surface colors (step 50): per-plane and per-gradient-stop emission brightness that
/// casts real path-traced bounce light onto surrounding surfaces while keeping non-emissive scenes
/// untouched.
@MainActor
struct EmissionTests {
    static let renderer = ReferenceImageTests.renderer

    /// A dark scene with no sun and no sky, so any light in the picture comes solely from
    /// emissive surfaces.
    static func darkScene(gradient: Bool) -> SceneModel {
        var scene = SceneModel()
        scene.lighting.sunBrightness = 0
        scene.lighting.skyBrightness = 0
        scene.lighting.bounces = 4
        scene.material.gradientAmount = gradient ? 1 : 0
        scene.material.foldAmount = 1
        scene.material.slopeAmount = 0
        return scene
    }

    /// Pixels' mean linear RGB brightness from an offscreen accumulation render.
    static func brightness(_ scene: SceneModel, width: Int = 120, height: Int = 90, samples: Int = 16) -> [Float] {
        let texture = renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                  scene: scene, debugView: .shaded)
        return texture.averageBrightness(samples: samples)
    }

    /// In total darkness (sun off, sky 0), an emissive plane color or gradient stop lights up the
    /// shape itself while the non-emissive twin stays completely black.
    @Test(arguments: [false, true])
    func emissiveSurfaceGlowsInTotalDarkness(gradient: Bool) {
        let dark = Self.darkScene(gradient: gradient)
        let darkPixels = Self.brightness(dark)
        #expect(darkPixels.max() == 0, "non-emissive scene in darkness should be completely black")

        var glowing = dark
        if gradient {
            glowing.material.gradientColours[0] = [1.0, 0.35, 0.05]
            glowing.material.gradientEmissions[0] = 4.0
        } else {
            glowing.material.planeColours[0] = [1.0, 0.35, 0.05]
            glowing.material.planeEmissions[0] = 4.0
        }
        let litPixels = Self.brightness(glowing)
        let bright = litPixels.filter { $0 > 0.2 }.count
        #expect(bright > litPixels.count / 50, "expected emissive patches to glow brightly, got \(bright) bright pixels")
    }

    /// Real path-traced bounce illumination: a matte white ground directly in front of a glowing
    /// box in total darkness stays completely black at 1 bounce (no direct light) and lights up
    /// brightly when bounce rays can reach the glowing box (4 bounces).
    @Test func emissiveFractalCastsRealBounceLightOntoMatteGround() {
        var scene = Self.darkScene(gradient: true)
        // Bare box [-1, 1]³ sitting on a matte ground at y = -1.01, viewed from above and in front
        // so the bottom quarter of the frame is purely matte ground facing the glowing box.
        scene.fractal = FurnaceTests.box
        scene.camera = OrbitCamera(target: [0, -0.8, 0.5], distance: 4.5, yaw: 0, pitch: 25, fieldOfView: 42)
        scene.material.gradientColours = Array(repeating: [1.0, 0.4, 0.1], count: Material.gradientColourCount)
        scene.material.gradientEmissions = Array(repeating: 6.0, count: Material.gradientColourCount)
        scene.ground = Ground(isShown: true, height: -1.01, colour: [0.9, 0.9, 0.9], roughness: 1, metal: 0, shape: .endless)

        let width = 120, height = 90
        func bottomStripMean(_ bounces: Int) -> Float {
            var s = scene
            s.lighting.bounces = bounces
            let pixels = Self.brightness(s, width: width, height: height, samples: 32)
            let start = (height * 4 / 5) * width
            let slice = pixels[start...]
            return slice.reduce(0, +) / Float(slice.count)
        }

        let oneBounce = bottomStripMean(1)
        let fourBounces = bottomStripMean(4)
        #expect(oneBounce < 0.001, "at 1 bounce the matte ground cannot receive bounce light (got \(oneBounce))")
        #expect(fourBounces > 0.15, "at 4 bounces the matte ground should be lit by the glowing fractal (got \(fourBounces))")
    }

    /// Model rules: missing keys in older files read as 0, out-of-range values clamp, short lists
    /// pad to full length, and resampling blends smoothly across different gradient counts.
    @Test func loadingClampingAndBlendingPreserveEmissionRules() throws {
        var material = Material()
        material.planeEmissions = [-5, 2, 500]
        material.gradientEmissions = [200, -1]
        let clamped = material.clamped()
        #expect(clamped.planeEmissions.count == Material.planeColourCount)
        #expect(clamped.planeEmissions[0] == 0 && clamped.planeEmissions[1] == 2 && clamped.planeEmissions[2] == 100)
        #expect(clamped.planeEmissions[3] == 0)
        #expect(clamped.gradientEmissions.count == Material.gradientColourCount)
        #expect(clamped.gradientEmissions[0] == 100 && clamped.gradientEmissions[1] == 0)

        // Blending a 2-stop glowing gradient with a 4-stop dark gradient resamples cleanly.
        var a = Material()
        a.gradientCount = 2
        a.gradientEmissions = [4, 0, 0, 0, 0]
        var b = Material()
        b.gradientCount = 4
        b.gradientEmissions = [0, 0, 0, 0, 0]
        let mid = Material.blend(a, b, 0.5)
        #expect(mid.gradientCount == 4)
        #expect(abs(mid.gradientEmissions[0] - 2.0) < 1e-6)
        #expect(abs(mid.gradientEmissions[2] - 0.0) < 1e-6)
        // Stop 1 of 4 lies halfway between stop 0 (4) and stop 1 (0) of the 2-stop ramp -> 2 -> blended with 0 -> 1.
        #expect(abs(mid.gradientEmissions[1] - 1.0) < 1e-6)
    }
}
