import Foundation
import Testing
@testable import Foldscape

/// Emissive surface colors (step 50): per-plane and per-gradient-stop emission brightness that
/// casts real path-traced bounce light onto surrounding surfaces while keeping non-emissive scenes
/// untouched.
@Suite(.tags(.gpu))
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

        // Older files without emission, gradientSource, or foldBlend open with safe defaults.
        let legacyJSON = Data("""
            { "dark": [0.2, 0.2, 0.2], "light": [0.8, 0.8, 0.8], "gradientSource": "unknownFutureMode" }
            """.utf8)
        let decoded = try JSONDecoder().decode(Material.self, from: legacyJSON).clamped()
        #expect(decoded.planeEmissions == Array(repeating: 0, count: Material.planeColourCount))
        #expect(decoded.gradientEmissions == Array(repeating: 0, count: Material.gradientColourCount))
        #expect(decoded.gradientSource == .orbit)
        #expect(decoded.gradientSourceMorph == nil)
        #expect(decoded.foldBlend == 0)

        // Color reset clears emissions; Finish reset and MaterialPreset keep them.
        var edited = Material()
        edited.planeEmissions[0] = 5
        edited.gradientEmissions[0] = 4
        edited.gradientSource = .crease
        edited.foldBlend = 0.5
        #expect(edited.withDefaultColours().planeEmissions[0] == 0)
        #expect(edited.withDefaultColours().gradientEmissions[0] == 0)
        #expect(edited.withDefaultColours().gradientSource == .orbit)
        #expect(edited.withDefaultColours().foldBlend == 0)
        #expect(edited.withDefaultFinish().gradientEmissions[0] == 4)
        #expect(edited.applying(.glazedCeramic).gradientEmissions[0] == 4)
    }

    /// Structural gradient sources (Orbit, Cavity, Creases) produce distinct renders on the GPU,
    /// and blending between two sources stays continuous and Swap-symmetric.
    @Test func structuralGradientSourcesRenderDistinctlyAndBlendSymmetrically() {
        func render(_ source: Material.GradientSource) -> [Float] {
            var scene = SceneModel()
            scene.material.gradientAmount = 1
            scene.material.gradientSource = source
            scene.material.gradientRepeat = 0.7
            scene.material.slopeAmount = 0
            scene.material.gradientCount = 3
            scene.material.gradientColours[0] = [0.95, 0.25, 0.05]
            scene.material.gradientColours[1] = [0.08, 0.12, 0.22]
            scene.material.gradientColours[2] = [0.85, 0.82, 0.75]
            return Self.brightness(scene, width: 100, height: 75, samples: 16)
        }
        let orbit = render(.orbit)
        let cavity = render(.cavity)
        let crease = render(.crease)
        func meanDiff(_ a: [Float], _ b: [Float]) -> Float {
            zip(a, b).map { abs($0 - $1) }.reduce(0, +) / Float(a.count)
        }
        #expect(meanDiff(orbit, cavity) > 0.01, "Cavity should differ visibly from Orbit")
        #expect(meanDiff(orbit, crease) > 0.01, "Creases should differ visibly from Orbit")
        #expect(meanDiff(cavity, crease) > 0.01, "Cavity and Creases should differ visibly from each other")

        // Smooth source crossfade is exact at both ends and Swap-symmetric at every t (including 0.5).
        for (sourceA, sourceB) in [(Material.GradientSource.cavity, Material.GradientSource.crease),
                                   (.curvature, .strata), (.rim, .veining)] {
            var a = Material(); a.gradientSource = sourceA
            var b = Material(); b.gradientSource = sourceB
            for t in [0.25, 0.5, 0.75] {
                let forward = Material.blend(a, b, t)
                let reverse = Material.blend(b, a, 1 - t)
                #expect(forward.gradientSource == reverse.gradientSource)
                #expect(forward.gradientSourceMorph?.source == reverse.gradientSourceMorph?.source)
                #expect(abs((forward.gradientSourceMorph?.amount ?? 0) - (reverse.gradientSourceMorph?.amount ?? 0)) < 1e-9)
            }
        }
    }

    /// All 7 expanded 3D coloring drivers render distinctly on the GPU, and Clamp mode pins outer
    /// values to the last stop instead of wrapping back to the first.
    @Test func expandedDriversRenderDistinctlyAndClampPinsEnds() {
        func render(_ configure: (inout Material) -> Void) -> [Float] {
            var scene = SceneModel()
            scene.material.gradientAmount = 1
            scene.material.gradientRepeat = 1.0
            scene.material.slopeAmount = 0
            scene.material.gradientCount = 3
            scene.material.gradientColours[0] = [0.95, 0.25, 0.05]
            scene.material.gradientColours[1] = [0.08, 0.12, 0.22]
            scene.material.gradientColours[2] = [0.85, 0.82, 0.75]
            configure(&scene.material)
            return Self.brightness(scene, width: 96, height: 72, samples: 8)
        }
        func meanDiff(_ a: [Float], _ b: [Float]) -> Float {
            zip(a, b).map { abs($0 - $1) }.reduce(0, +) / Float(a.count)
        }

        let orbit = render { $0.gradientSource = .orbit }
        let expanded: [Material.GradientSource] = [.curvature, .rim, .strata, .radial, .planeTrap, .iteration, .veining]
        var rendered: [Material.GradientSource: [Float]] = [:]
        for source in expanded {
            let img = render { $0.gradientSource = source }
            rendered[source] = img
            let allFinite = img.allSatisfy(\.isFinite)
            #expect(allFinite, "\(source) produced non-finite pixels")
            #expect(meanDiff(img, orbit) > 0.005, "\(source) should differ visibly from Orbit")
        }
        #expect(meanDiff(rendered[.curvature]!, rendered[.rim]!) > 0.005)
        #expect(meanDiff(rendered[.strata]!, rendered[.radial]!) > 0.005)
        #expect(meanDiff(rendered[.planeTrap]!, rendered[.iteration]!) > 0.005)
        #expect(meanDiff(rendered[.veining]!, rendered[.strata]!) > 0.005)

        // Clamp mode with [0.0, 0.25] pushes almost all outer faces to the bright last stop (0.85),
        // making the shape visibly brighter than the same ramp wrapped with Repeat 3.
        let wrapped = render {
            $0.gradientSource = .cavity
            $0.gradientRepeat = 3.0
            $0.gradientClamp = false
        }
        let clamped = render {
            $0.gradientSource = .cavity
            $0.gradientClamp = true
            $0.gradientMin = 0.0
            $0.gradientMax = 0.25
        }
        let meanWrapped = wrapped.reduce(0, +) / Float(wrapped.count)
        let meanClamped = clamped.reduce(0, +) / Float(clamped.count)
        #expect(meanClamped > meanWrapped + 0.02, "Clamping Cavity to [0, 0.25] should hold bright outer stop")
    }
}
