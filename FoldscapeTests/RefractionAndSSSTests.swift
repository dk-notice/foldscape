import Foundation
import Metal
import simd
import Testing
@testable import Foldscape

/// Step 67b: GPU checks for refractive glass / crystal (internal SDF ray marching, Snell/Fresnel
/// refraction, Beer–Lambert absorption) and multi-bounce volumetric subsurface scattering
/// (`Shaders/PathTracer.h`, `Shaders/Marcher.h`, `Shaders/Gloss.h`). Energy conservation lives
/// in `FurnaceTests`.
@Suite(.tags(.gpu))
@MainActor
struct RefractionAndSSSTests {
    static let renderer = FurnaceTests.renderer
    static let width = 120, height = 90

    /// A bare solid slab in front of a bright sky with no direct sun, so transmission
    /// through the solid is cleanly separated from front-face diffuse lighting.
    static func backlitGlassScene() -> SceneModel {
        var fractal = Fractal.reference
        fractal.iterations = 0
        fractal.shape = BaseShape(kind: .slab, size: 1.5, thickness: 0.25, rounding: 0)
        var lighting = Lighting()
        lighting.sunBrightness = 0
        lighting.skyBrightness = 1.0
        lighting.skyHorizon = [1, 1, 1]
        lighting.skyZenith = [1, 1, 1]
        lighting.bounces = 4
        var scene = SceneModel(
            camera: OrbitCamera(target: [0, 0, 0], distance: 3.2, yaw: 0, pitch: 85, fieldOfView: 42),
            fractal: fractal,
            lighting: lighting
        )
        scene.material.gradientColours = Array(repeating: [0.95, 0.95, 0.95], count: Material.gradientColourCount)
        scene.material.slopeAmount = 0
        scene.material.roughness = 0.02
        return scene
    }

    /// Bug fix (2026-12-24): where light leaves the glass, the roughness is the one found where
    /// it went in (the Roughness driver's or Cut Face's), not the slider's. Glass polished by
    /// its driver, with the slider at 1, must look like glass polished by the slider; its exits
    /// used to be fully frosted.
    @Test func glassLeavesWithTheRoughnessItEnteredWith() {
        var bySlider = Self.backlitGlassScene()
        bySlider.camera.pitch = 50
        bySlider.lighting.skyHorizon = [1, 1, 1]
        bySlider.lighting.skyZenith = [0, 0, 0]
        bySlider.material.transmission = 1
        bySlider.material.roughness = 0.02
        var byDriver = bySlider
        byDriver.material.roughness = 1
        byDriver.material.roughnessDriver = MaterialDriver(source: .orbit, low: 0.02, high: 0.02)

        func picture(_ scene: SceneModel) -> [Float] {
            Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 32,
                                             scene: scene, debugView: .shaded).averageBrightness(samples: 32)
        }
        let a = picture(bySlider), b = picture(byDriver)
        let difference = zip(a, b).map { abs($0 - $1) }.reduce(0, +) / Float(a.count)
        let level = a.reduce(0, +) / Float(a.count)
        #expect(level > 0.05)
        #expect(difference < 0.05 * level, "driver-polished glass differs from slider-polished: \(difference) of \(level)")
    }

    /// Refractive glass transmits light cleanly through a solid slab where an opaque dark material
    /// blocks the sky behind it, and Beer–Lambert absorption darkens thick/short-depth glass more
    /// than clear long-depth glass.
    @Test func glassTransmitsAndAbsorbsByDepth() {
        // Put the bright sky only in the lower hemisphere (behind the horizontal slab viewed from
        // above) so front-face reflection sees black and only transmitted rays see bright light.
        var base = Self.backlitGlassScene()
        base.lighting.skyHorizon = [1.0, 1.0, 1.0]
        base.lighting.skyZenith = [0.0, 0.0, 0.0]
        // Colored tint so absorption depth visibly deepens color.
        base.material.gradientColours = Array(repeating: [0.25, 0.85, 0.45], count: Material.gradientColourCount)

        var opaque = base
        opaque.material.transmission = 0

        var clearGlass = base
        clearGlass.material.transmission = 1
        clearGlass.material.ior = 1.5
        clearGlass.material.absorptionDepth = 2.0

        var deepGlass = clearGlass
        deepGlass.material.absorptionDepth = 0.12

        let center = (Self.height / 2) * Self.width + (Self.width / 2)
        let opaqueVal = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 16,
                                                         scene: opaque, debugView: .shaded).averageBrightness(samples: 16)[center]
        let clearVal = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 16,
                                                        scene: clearGlass, debugView: .shaded).averageBrightness(samples: 16)[center]
        let deepVal = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 16,
                                                       scene: deepGlass, debugView: .shaded).averageBrightness(samples: 16)[center]

        #expect(clearVal.isFinite && deepVal.isFinite)
        #expect(clearVal > opaqueVal + 0.15, "Clear glass (\(clearVal)) should transmit far more light than opaque (\(opaqueVal))")
        #expect(clearVal > deepVal + 0.05, "Longer absorption depth (\(clearVal)) should transmit more than short depth (\(deepVal))")
    }

    /// Bug fix (2026-12-31, outside review #5): a ray that runs inside tinted glass until Max
    /// Distance, in a shape whose solid has no end, shows the sky behind as dark as that much
    /// glass makes it. It showed the sky untouched. Here the Sphere Inversion's center is in the
    /// solid, so the solid fills everything far away, and the camera sits in the hollow it
    /// leaves round the center: every ray into the glass ends at Max Distance.
    /// Clear glass absorbs nothing and must stay as bright (a fix that ended such rays dark
    /// would blacken it).
    @Test func tintedGlassWithNoFarSideDarkensTheSkyBehindIt() {
        var clear = Self.backlitGlassScene()
        clear.fractal.warp.inversionEnabled = true
        clear.fractal.warp.inversionCenter = [0, 0, 0]
        clear.fractal.warp.inversionRadius = 1
        clear.fractal.warp.maxMarchDistance = 20
        clear.camera = OrbitCamera(target: [0, 0, 0], distance: 0.05, yaw: 0, pitch: 85, fieldOfView: 42)
        clear.material.transmission = 1
        clear.material.gradientColours = Array(repeating: [1, 1, 1], count: Material.gradientColourCount)
        clear.material.absorptionDepth = Material.absorptionDepthRange.upperBound
        var tinted = clear
        tinted.material.gradientColours = Array(repeating: [0.25, 0.85, 0.45], count: Material.gradientColourCount)
        tinted.material.absorptionDepth = 0.12

        func level(_ scene: SceneModel) -> Float {
            let picture = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 16,
                                                           scene: scene, debugView: .shaded).averageBrightness(samples: 16)
            return picture.reduce(0, +) / Float(picture.count)
        }
        let clearLevel = level(clear), tintedLevel = level(tinted)
        #expect(clearLevel > 0.5, "clear glass with no far side should show the white sky: \(clearLevel)")
        #expect(tintedLevel < 0.2 * clearLevel, "tinted glass \(tintedLevel) against clear glass \(clearLevel)")
    }

    /// Glass takes the whole non-metal part of a part-metal surface (bug fix, 2027-01-01). Metal
    /// blends two materials, so with Glass 1 a half-metal is half glass and half metal, and
    /// nothing of it is the plain surface a non-metal has without Glass. Before the fix what
    /// Glass left was blended by Metal a second time: half glass, a quarter metal and a quarter
    /// plain surface.
    /// A white polished box under the sun with a black sky: the plain surface is lit all over
    /// its sunlit faces, while glass and a polished metal show little but a highlight, so the
    /// picture's brightness tells how much plain surface there is. The box is convex, so each
    /// path meets the outside once and the pictures add up as the shares do.
    /// Glass 1 at Metal 0.5 is halfway between glass and metal; Glass 0.5 at Metal 0.5 is half
    /// metal, a quarter glass and a quarter plain.
    @Test(arguments: [1.0, 0.5])
    func glassTakesTheWholeNonMetalPartOfAHalfMetal(glass: Double) {
        func level(metal: Double, glass: Double) -> Float {
            var scene = FurnaceTests.furnace(FurnaceTests.box)
            scene.lighting.skyBrightness = 0
            scene.lighting.sunBrightness = 2
            scene.lighting.sunFollowsCamera = true
            scene.lighting.sunAzimuth = 30
            scene.lighting.sunElevation = 40
            scene.material.roughness = 0.2
            scene.material.metal = metal
            scene.material.transmission = glass
            let picture = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 16,
                                                           scene: scene, debugView: .shaded).averageBrightness(samples: 16)
            return picture.reduce(0, +) / Float(picture.count)
        }
        let plain = level(metal: 0, glass: 0), allGlass = level(metal: 0, glass: 1)
        let allMetal = level(metal: 1, glass: 1)
        let halfMetal = level(metal: 0.5, glass: glass)
        let nonMetalPart = Float(glass) * allGlass + Float(1 - glass) * plain
        let expected = (allMetal + nonMetalPart) / 2
        // What tells the shares apart: the plain surface against the glass and the metal.
        let range = plain - max(allGlass, allMetal)
        #expect(range > 0.05, "the plain surface should be much the brightest: \(plain), glass \(allGlass), metal \(allMetal)")
        #expect(abs(halfMetal - expected) < 0.03 * range + 0.001,
                "Metal 0.5 with Glass \(glass) gives \(halfMetal); its shares of plain \(plain), glass \(allGlass) and metal \(allMetal) give \(expected)")
    }

    /// Higher IOR increases head-on dielectric Fresnel reflection off the front face (e.g. diamond
    /// IOR 2.4 reflects ~17% head-on vs ~2% for water IOR 1.33).
    @Test func higherIORIncreasesFrontFresnelReflection() {
        // Bright zenith sky in front of the slab, dark horizon behind it, so head-on brightness
        // measures front-face dielectric Fresnel reflection.
        var lowIOR = Self.backlitGlassScene()
        lowIOR.lighting.skyHorizon = [0.0, 0.0, 0.0]
        lowIOR.lighting.skyZenith = [2.0, 2.0, 2.0]
        lowIOR.material.gradientColours = Array(repeating: [0.05, 0.05, 0.05], count: Material.gradientColourCount)
        lowIOR.material.transmission = 1
        lowIOR.material.absorptionDepth = 0.05
        lowIOR.material.ior = 1.15

        var highIOR = lowIOR
        highIOR.material.ior = 2.4

        let center = (Self.height / 2) * Self.width + (Self.width / 2)
        let lowVal = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 32,
                                                      scene: lowIOR, debugView: .shaded).averageBrightness(samples: 32)[center]
        let highVal = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 32,
                                                       scene: highIOR, debugView: .shaded).averageBrightness(samples: 32)[center]
        #expect(highVal > lowVal + 0.1, "Higher IOR (\(highVal)) should reflect more head-on than lower IOR (\(lowVal))")
    }

    /// A dark matte slab seen from above with the sun under it and no sky: what shows on its
    /// face came through it. `sunElevation` -85 is straight behind, as the camera sees it.
    static func backlitSlab(thickness: Double, sunElevation: Double) -> SceneModel {
        var fractal = Fractal.reference
        fractal.iterations = 0
        fractal.shape = BaseShape(kind: .slab, size: 1.5, thickness: thickness, rounding: 0)
        var lighting = Lighting()
        lighting.sunAzimuth = 0
        lighting.sunElevation = sunElevation
        lighting.sunFollowsCamera = false
        lighting.sunSize = 1
        lighting.sunBrightness = 4.0
        lighting.sunColour = [1, 1, 1]
        lighting.skyBrightness = 0
        lighting.bounces = 4
        var scene = SceneModel(
            camera: OrbitCamera(target: [0, 0, 0], distance: 3.4, yaw: 0, pitch: 85, fieldOfView: 42),
            fractal: fractal,
            lighting: lighting
        )
        scene.material.gradientColours = Array(repeating: [0.2, 0.2, 0.2], count: Material.gradientColourCount)
        scene.material.slopeAmount = 0
        scene.material.roughness = 1.0
        return scene
    }

    /// Multi-bounce volumetric subsurface scattering carries light through a solid block from a
    /// backlit sun into the shadowed front face, where an opaque block with no sky stays black.
    @Test func volumetricSSSTransmitsBacklitSunThroughSolid() {
        let base = Self.backlitSlab(thickness: 0.22, sunElevation: -85)

        var sss = base
        sss.material.subsurface = 1.0
        sss.material.subsurfaceDepth = 0.35
        sss.material.subsurfaceColour = [1.0, 0.75, 0.45]

        let center = (Self.height / 2) * Self.width + (Self.width / 2)
        let opaqueVal = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 32,
                                                         scene: base, debugView: .shaded).averageBrightness(samples: 32)[center]
        let sssVal = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 32,
                                                      scene: sss, debugView: .shaded).averageBrightness(samples: 32)[center]
        #expect(opaqueVal < 1e-4, "Opaque backlit slab with black sky should be dark (\(opaqueVal))")
        #expect(sssVal > 0.15 && sssVal.isFinite, "Volumetric SSS slab should glow from the backlit sun (\(sssVal))")
    }

    /// Directionality (step 89) sends the light straight on inside the solid, and in and out
    /// of it: a thin slab with the sun right behind it glows far brighter, a thick one gains
    /// much less (its light has lost its direction by the time it is through), and with the
    /// sun well off to one side the thin slab is dimmer than without it, because that light
    /// now goes on past the camera. A direction that was only kept inside the walk, or a
    /// lobe pointing the wrong way, fails the first; a plain deeper reach fails the other two.
    @Test func directionalityLightsAThinBacklitSlabAndNotAThickOne() {
        func glow(thickness: Double, depth: Double, sunElevation: Double, directionality: Double) -> Float {
            var scene = Self.backlitSlab(thickness: thickness, sunElevation: sunElevation)
            scene.material.subsurface = 1.0
            scene.material.subsurfaceDepth = depth
            scene.material.subsurfaceColour = [1.0, 0.75, 0.45]
            scene.material.subsurfaceAnisotropy = directionality
            let picture = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 32,
                                                           scene: scene, debugView: .shaded).averageBrightness(samples: 32)
            // The middle of the slab, a hundred pixels: one pixel of 32 samples is too noisy.
            var sum: Float = 0
            for y in (Self.height / 2 - 5)..<(Self.height / 2 + 5) {
                for x in (Self.width / 2 - 5)..<(Self.width / 2 + 5) { sum += picture[y * Self.width + x] }
            }
            return sum / 100
        }
        let thinPlain = glow(thickness: 0.1, depth: 0.35, sunElevation: -85, directionality: 0)
        let thinForward = glow(thickness: 0.1, depth: 0.35, sunElevation: -85, directionality: 0.9)
        let thickPlain = glow(thickness: 0.5, depth: 0.15, sunElevation: -85, directionality: 0)
        let thickForward = glow(thickness: 0.5, depth: 0.15, sunElevation: -85, directionality: 0.9)
        let sidePlain = glow(thickness: 0.1, depth: 0.35, sunElevation: -25, directionality: 0)
        let sideForward = glow(thickness: 0.1, depth: 0.35, sunElevation: -25, directionality: 0.9)
        let allFinite = [thinPlain, thinForward, thickPlain, thickForward, sidePlain, sideForward].allSatisfy { $0.isFinite }
        #expect(allFinite)
        #expect(thinForward > 2 * thinPlain, "thin, sun behind: \(thinPlain) without, \(thinForward) with")
        #expect(thickForward / thickPlain < 0.6 * thinForward / thinPlain,
                "the thick slab gained as much as the thin one: \(thickPlain) to \(thickForward)")
        #expect(sideForward < 0.8 * sidePlain, "thin, sun to one side: \(sidePlain) without, \(sideForward) with")
    }
}
