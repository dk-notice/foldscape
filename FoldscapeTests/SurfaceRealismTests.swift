import Foundation
import Metal
import simd
import Testing
@testable import Foldscape

/// Step 66b: GPU checks for procedural micro-surface bump, velvet/mineral sheen, and thin-edge
/// translucency (`Shaders/PathTracer.h`, `Shaders/Gloss.h`). Energy conservation lives in
/// `FurnaceTests`; water drift and wind direction live in `GroundTests`.
@Suite(.tags(.gpu))
@MainActor
struct SurfaceRealismTests {
    static let renderer = FurnaceTests.renderer
    static let width = 120, height = 90

    /// A dark matte bare box lit by a single sun from the front-right so micro-bump, sheen, and
    /// backlighting show cleanly without fractal bounce noise.
    static func litScene(shape: BaseShape = BaseShape(kind: .box, size: 1, thickness: 1, rounding: 0)) -> SceneModel {
        var fractal = Fractal.reference
        fractal.iterations = 0
        fractal.shape = shape
        var lighting = Lighting()
        lighting.sunAzimuth = 35
        lighting.sunElevation = 30
        lighting.sunFollowsCamera = false
        lighting.sunSize = 1
        lighting.sunBrightness = 2.5
        lighting.sunColour = [1, 1, 1]
        lighting.skyBrightness = 0.15
        lighting.skyHorizon = [0.2, 0.2, 0.2]
        lighting.skyZenith = [0.2, 0.2, 0.2]
        lighting.bounces = 2
        var scene = SceneModel(
            camera: OrbitCamera(target: [0, 0, 0], distance: 4.2, yaw: 0, pitch: 15, fieldOfView: 42),
            fractal: fractal,
            lighting: lighting
        )
        let dark = SIMD3<Double>(repeating: 0.08)
        scene.material.gradientColours = Array(repeating: dark, count: Material.gradientColourCount)
        scene.material.slopeAmount = 0
        return scene
    }

    /// Every micro-bump pattern perturbs the shading normal visible in the Normals debug view
    /// while leaving every pixel finite.
    @Test(arguments: Material.BumpPattern.allCases)
    func microBumpPerturbsNormals(pattern: Material.BumpPattern) {
        let base = Self.litScene()
        var bumped = base
        if pattern == .grooves { bumped.fractal.iterations = 4 }
        var plain = bumped
        plain.material.bump = 0
        bumped.material.bump = 0.8
        bumped.material.bumpSize = 0.12
        bumped.material.bumpPattern = pattern

        let a = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 1,
                                                 scene: plain, debugView: .normals).averageBrightness(samples: 1)
        let b = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 1,
                                                 scene: bumped, debugView: .normals).averageBrightness(samples: 1)
        #expect(b.allSatisfy { $0.isFinite })
        let changed = zip(a, b).count { abs($0 - $1) > 1e-3 }
        #expect(changed > 200, "\(pattern) should perturb normals across the shape (\(changed) pixels changed)")
    }

    /// Velvet/mineral sheen brightens a dark matte shape with a soft grazing highlight.
    @Test func sheenBrightensDarkSurface() {
        let base = Self.litScene()
        var withSheen = base
        withSheen.material.sheen = 1.0
        withSheen.material.sheenRoughness = 0.45
        withSheen.material.sheenColour = [1, 1, 1]

        let a = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 16,
                                                 scene: base, debugView: .shaded).averageBrightness(samples: 16)
        let b = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 16,
                                                 scene: withSheen, debugView: .shaded).averageBrightness(samples: 16)
        let meanA = a.reduce(0, +) / Float(a.count)
        let meanB = b.reduce(0, +) / Float(b.count)
        #expect(meanB > meanA + 0.03, "Sheen should brighten the dark matte shape: \(meanB) vs \(meanA)")
    }

    /// Backlit thin-edge translucency makes a thin slab glow brightly from behind while a thick
    /// box of the same silhouette stays dark.
    @Test func translucencyBacklightsThinSlabMoreThanThickBox() {
        var thin = Self.litScene(shape: BaseShape(kind: .slab, size: 1.0, thickness: 0.06, rounding: 0))
        // Put the camera looking down at the slab from above and the sun directly beneath it.
        thin.camera = OrbitCamera(target: [0, 0, 0], distance: 4.0, yaw: 0, pitch: 80, fieldOfView: 42)
        thin.lighting.sunElevation = -80
        thin.lighting.skyBrightness = 0
        thin.lighting.bounces = 1
        thin.material.translucency = 1.0
        thin.material.translucencyDepth = 0.25
        thin.material.translucencyColour = [1.0, 0.8, 0.4]

        var thick = thin
        thick.fractal.shape = BaseShape(kind: .box, size: 1.0, thickness: 1.0, rounding: 0)

        var off = thin
        off.material.translucency = 0

        let center = (Self.height / 2) * Self.width + (Self.width / 2)
        let thinVal = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 4,
                                                       scene: thin, debugView: .shaded).averageBrightness(samples: 4)[center]
        let thickVal = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 4,
                                                        scene: thick, debugView: .shaded).averageBrightness(samples: 4)[center]
        let offVal = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 4,
                                                      scene: off, debugView: .shaded).averageBrightness(samples: 4)[center]
        #expect(offVal < 1e-4, "Backlit slab with translucency 0 should be dark (\(offVal))")
        #expect(thinVal > 0.2, "Thin backlit slab should glow brightly (\(thinVal))")
        #expect(thinVal > thickVal * 5, "Thin slab (\(thinVal)) should transmit far more than thick box (\(thickVal))")
    }
    /// Bug fix (2026-12-24): a light the ground hides gives no backlight. The sun is under an
    /// opaque ground here, and the thin slab above it used to glow as if the ground weren't there.
    @Test func translucencyTakesNoLightFromUnderTheGround() {
        var open = Self.litScene(shape: BaseShape(kind: .slab, size: 1.0, thickness: 0.06, rounding: 0))
        open.camera = OrbitCamera(target: [0, 0, 0], distance: 4.0, yaw: 0, pitch: 80, fieldOfView: 42)
        open.lighting.sunElevation = -80
        open.lighting.skyBrightness = 0
        open.lighting.bounces = 1
        open.material.translucency = 1.0
        open.material.translucencyDepth = 0.25
        var hidden = open
        hidden.ground.isShown = true
        hidden.ground.height = -1

        let center = (Self.height / 2) * Self.width + (Self.width / 2)
        func middle(_ scene: SceneModel) -> Float {
            Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 4,
                                             scene: scene, debugView: .shaded).averageBrightness(samples: 4)[center]
        }
        let openVal = middle(open), hiddenVal = middle(hidden)
        #expect(openVal > 0.2, "with no ground the slab glows (\(openVal))")
        #expect(hiddenVal < 0.01 * openVal, "the ground hides the sun, so no backlight (\(hiddenVal) against \(openVal))")
    }
    /// Bug fix (2026-12-24): with an extra light in the scene, lights behind a surface were left
    /// out from a path's third hit on, and translucency's backlight with them. A pass through
    /// glass uses up two hits, so everything seen through translucent glass lost its backlight.
    /// A near-black extra light must not darken the picture.
    @Test func aDimExtraLightDoesNotDarkenTranslucencySeenThroughGlass() {
        var sunOnly = Self.litScene()
        sunOnly.fractal = Fractal.reference
        sunOnly.fractal.iterations = 6
        sunOnly.camera = OrbitCamera(target: [0, 0, 0], distance: 2.6, yaw: 0, pitch: 15, fieldOfView: 42)
        sunOnly.lighting.sunAzimuth = 180
        sunOnly.lighting.sunElevation = 5
        sunOnly.lighting.skyBrightness = 0
        sunOnly.lighting.bounces = 6
        let white = SIMD3<Double>(repeating: 0.95)
        sunOnly.material.gradientColours = Array(repeating: white, count: Material.gradientColourCount)
        sunOnly.material.roughness = 0.05
        sunOnly.material.transmission = 0.9
        sunOnly.material.translucency = 1.0
        sunOnly.material.translucencyDepth = 0.5
        sunOnly.material.translucencyColour = [1, 1, 1]
        var withDim = sunOnly
        var dim = Light()
        dim.brightness = 1e-4
        dim.azimuth = 20
        dim.elevation = 40
        withDim.lighting.lights = [dim]

        func mean(_ scene: SceneModel) -> Float {
            let values = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 64,
                                                          scene: scene, debugView: .shaded).averageBrightness(samples: 64)
            return values.reduce(0, +) / Float(values.count)
        }
        let a = mean(sunOnly), b = mean(withDim)
        #expect(a > 0.01, "the backlit shape glows (\(a))")
        #expect(abs(b - a) < 0.03 * a, "a near-black extra light changed the picture: \(b) against \(a)")
    }
}
