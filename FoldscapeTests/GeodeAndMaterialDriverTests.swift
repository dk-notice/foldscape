import Foundation
import simd
import Testing
@testable import Foldscape

/// True Geode Cutout (Cut Face override) and decoupled material drivers (step 64b):
/// verifies that Cut Face overrides only exposed cut-face pixels (solid geode core, emissive
/// interior, and banded agate `colourAmount = 0`), that all four decoupled material drivers
/// alter shading independently of base Color, that energy conservation holds in a unit white
/// furnace, and that blending / presets obey model rules.
@Suite(.tags(.gpu))
@MainActor
struct GeodeAndMaterialDriverTests {
    private static let width = 96
    private static let height = 64
    private static let samples = 16

    private static func render(_ scene: SceneModel, samples: Int = Self.samples, debugView: DebugView = .shaded) -> PixelImage {
        let texture = ReferenceImageTests.renderer.renderOffscreen(
            width: width, height: height, samples: samples, scene: scene, debugView: debugView)
        return PixelImage(texture: texture)
    }

    private static func meanAbsDiff(_ a: PixelImage, _ b: PixelImage) -> Double {
        var total = 0.0
        for i in stride(from: 0, to: a.bytes.count, by: 4) {
            total += abs(Double(a.bytes[i]) - Double(b.bytes[i]))
            total += abs(Double(a.bytes[i + 1]) - Double(b.bytes[i + 1]))
            total += abs(Double(a.bytes[i + 2]) - Double(b.bytes[i + 2]))
        }
        return total / Double((a.bytes.count / 4) * 3 * 255)
    }

    /// Enabling Cut Face on a sliced fractal changes the exposed cut cross-section while leaving
    /// Cut Face off identical to Step 54's cutout, and `colourAmount == 0` preserves interior bands.
    @Test func cutFaceOverridesCutCrossSectionForSolidAndAgateModes() {
        var base = SceneModel()
        base.fractal.cutout = Cutout(kind: .slice, azimuth: -126, elevation: 24, offset: 0)
        let plainAlbedo = Self.render(base, samples: 1, debugView: .albedo)

        var solid = base
        solid.material.cutFace = CutFace(isEnabled: true, colour: [0.9, 0.1, 0.1], colourAmount: 1,
                                         roughness: 0.15, metal: 0, coat: 0, emission: 0)
        let solidAlbedo = Self.render(solid, samples: 1, debugView: .albedo)

        var agate = base
        agate.material.cutFace = CutFace(isEnabled: true, colour: [0.9, 0.1, 0.1], colourAmount: 0,
                                         roughness: 0.1, metal: 1, coat: 0, emission: 0)
        let agateAlbedo = Self.render(agate, samples: 1, debugView: .albedo)

        // Solid cut face changes cut-face pixels strongly (red override vs pastel gradient).
        #expect(Self.meanAbsDiff(plainAlbedo, solidAlbedo) > 0.02, "solid Cut Face should paint the exposed slice")
        // Banded agate (`colourAmount == 0`) keeps the exact interior albedo colors on the slice.
        #expect(Self.meanAbsDiff(plainAlbedo, agateAlbedo) < 1e-4, "agate Cut Face (colourAmount 0) should preserve interior bands")

        // Yet in shaded mode, agate's metallic polished finish changes shading markedly vs matte.
        let plainShaded = Self.render(base)
        let agateShaded = Self.render(agate)
        #expect(Self.meanAbsDiff(plainShaded, agateShaded) > 0.008, "agate Cut Face finish should alter shaded reflections")
    }

    /// An emissive Cut Face brightens the rendered scene with path-traced glow.
    @Test func emissiveCutFaceBrightensCutSpecimen() {
        var dark = SceneModel()
        dark.fractal.cutout = Cutout(kind: .sphere, center: [-0.9, 0.5, -0.65], radius: 1.15)
        dark.lighting.sunBrightness = 0
        dark.lighting.skyBrightness = 0
        let unlit = Self.render(dark, samples: 8)

        var glowing = dark
        glowing.material.cutFace = CutFace(isEnabled: true, colour: [1.0, 0.6, 0.2], colourAmount: 1,
                                           roughness: 1, metal: 0, coat: 0, emission: 4.0)
        let lit = Self.render(glowing, samples: 8)
        #expect(Self.meanAbsDiff(unlit, lit) > 0.05, "emissive Cut Face should emit light in a dark scene")
    }

    /// Each of the four decoupled material drivers (Roughness, Metal, Coat, Emission) alters
    /// shading independently of base Color, and inverting `rangeMax < rangeMin` changes the result.
    @Test func decoupledMaterialDriversAffectShadingIndependently() {
        let base = SceneModel()
        let baseImg = Self.render(base)

        var rough = base
        rough.material.roughnessDriver = MaterialDriver(source: .curvature, rangeMin: 0.3, rangeMax: 0.7, low: 1.0, high: 0.05)
        let roughImg = Self.render(rough)
        #expect(Self.meanAbsDiff(baseImg, roughImg) > 0.005, "Roughness driver should alter highlights/reflections")

        var roughInverted = rough
        roughInverted.material.roughnessDriver.rangeMin = 0.7
        roughInverted.material.roughnessDriver.rangeMax = 0.3
        let roughInvImg = Self.render(roughInverted)
        #expect(Self.meanAbsDiff(roughImg, roughInvImg) > 0.005, "inverting Min/Max should invert the Roughness driver")

        var metal = base
        metal.material.roughness = 0.25
        let shinyBase = Self.render(metal)
        metal.material.metalDriver = MaterialDriver(source: .crease, rangeMin: 0.0, rangeMax: 0.6, low: 0.0, high: 1.0)
        let metalImg = Self.render(metal)
        #expect(Self.meanAbsDiff(shinyBase, metalImg) > 0.01, "Metal driver should alter metallic reflection")

        var coat = base
        coat.material.coatDriver = MaterialDriver(source: .cavity, rangeMin: 0.1, rangeMax: 0.8, low: 0.0, high: 1.0)
        let coatImg = Self.render(coat)
        #expect(Self.meanAbsDiff(baseImg, coatImg) > 0.01, "Coat driver should darken and glaze driven areas")

        var emit = base
        emit.lighting.sunBrightness = 0
        emit.lighting.skyBrightness = 0
        let darkImg = Self.render(emit, samples: 8)
        emit.material.emissionDriver = MaterialDriver(source: .crease, rangeMin: 0.5, rangeMax: 0.0, low: 0.0, high: 5.0)
        emit.material.emissionDriverColour = [1.0, 0.4, 0.1]
        let emitImg = Self.render(emit, samples: 8)
        #expect(Self.meanAbsDiff(darkImg, emitImg) > 0.03, "Emission driver should glow in dark crevices")
    }

    /// Driven Roughness/Metal/Coat and Cut Face obey single-sample energy conservation under a
    /// unit white furnace (no pixel exceeds 1.0).
    @Test func cutFaceAndMaterialDriversConserveEnergyInWhiteFurnace() throws {
        var scene = FurnaceTests.furnace(Fractal.reference)
        scene.fractal.cutout = Cutout(kind: .slice, azimuth: -126, elevation: 24, offset: 0)
        scene.material.cutFace = CutFace(isEnabled: true, colour: [1, 1, 1], colourAmount: 1,
                                         roughness: 0.2, metal: 0.8, coat: 0.9, emission: 0)
        scene.material.roughnessDriver = MaterialDriver(source: .curvature, rangeMin: 0.2, rangeMax: 0.8, low: 0.9, high: 0.1)
        scene.material.metalDriver = MaterialDriver(source: .crease, rangeMin: 0.0, rangeMax: 0.8, low: 0.0, high: 1.0)
        scene.material.coatDriver = MaterialDriver(source: .cavity, rangeMin: 0.0, rangeMax: 1.0, low: 0.0, high: 1.0)

        try FurnaceTests.expectNoLightCreated(FurnaceTests.averages(scene))
    }

    /// Blending an enabled Cut Face or MaterialDriver against a disabled default fades smoothly
    /// without popping, and MaterialPreset disables finish drivers while keeping Emission and Cut Face.
    @Test func blendingAndMaterialPresetRulesHold() {
        var driven = Material()
        driven.cutFace = CutFace(isEnabled: true, colour: [0.8, 0.3, 0.2], colourAmount: 1,
                                 roughness: 0.1, metal: 0.5, coat: 0.4, emission: 2.0)
        driven.roughnessDriver = MaterialDriver(source: .curvature, rangeMin: 0.2, rangeMax: 0.8, low: 0.9, high: 0.1)
        driven.metalDriver = MaterialDriver(source: .crease, rangeMin: 0.0, rangeMax: 0.5, low: 0.0, high: 1.0)
        driven.coatDriver = MaterialDriver(source: .cavity, rangeMin: 0.0, rangeMax: 1.0, low: 0.0, high: 0.8)
        driven.emissionDriver = MaterialDriver(source: .radial, rangeMin: 0.2, rangeMax: 0.9, low: 0.0, high: 4.0)

        let plain = Material()
        let mid = Material.blend(plain, driven, 0.5)
        #expect(mid.cutFace.isEnabled && abs(mid.cutFace.amount - 0.5) < 1e-9)
        #expect(mid.roughnessDriver.source == .curvature)
        #expect(abs(mid.roughnessDriver.high - 0.55) < 1e-9) // halfway between plain.roughness (1.0) and 0.1
        #expect(mid.emissionDriver.source == .radial && abs(mid.emissionDriver.high - 2.0) < 1e-9)

        let gold = driven.applying(.gold)
        #expect(!gold.roughnessDriver.isEnabled && !gold.metalDriver.isEnabled && !gold.coatDriver.isEnabled)
        #expect(gold.emissionDriver.isEnabled && gold.cutFace.isEnabled)
    }

    /// A Roughness and Metal per color against drivers: next to the per-color end each color still
    /// has its own (Kintsugi Basalt's gold veins stay metal in dull stone), next to the driven end
    /// the drivers rule. A coat and a driven glow, which have no per-color values, fade too.
    @Test func driversFadeOverPerColourFinishes() throws {
        let kintsugi = try SceneModel.builtInPreset("Kintsugi Basalt")
        try #require(kintsugi.material.finishPerColour && !kintsugi.material.metalDriver.isEnabled)
        var driven = kintsugi
        driven.material.finishPerColour = false
        driven.material.roughnessDriver = MaterialDriver(source: .cavity, low: 0.9, high: 0.1)
        driven.material.metalDriver = MaterialDriver(source: .cavity, low: 0, high: 1)
        driven.material.coatDriver = MaterialDriver(source: .cavity, low: 1, high: 1)
        driven.material.emissionDriver = MaterialDriver(source: .cavity, low: 2, high: 2)

        for (a, b, nearColours, nearDriven) in [(kintsugi, driven, 0.001, 0.999), (driven, kintsugi, 0.999, 0.001)] {
            let colours = MaterialUniforms(Material.blend(a.material, b.material, nearColours))
            #expect(colours.roughnessDriver.amount < 0.01 && colours.metalDriver.amount < 0.01)
            #expect(abs(colours.coatDriver.high - Float(kintsugi.material.coat)) < 0.01 && colours.emissionDriver.high < 0.01)
            let drivers = MaterialUniforms(Material.blend(a.material, b.material, nearDriven))
            #expect(drivers.roughnessDriver.amount > 0.99 && drivers.metalDriver.amount > 0.99)
            #expect(drivers.coatDriver.high > 0.99 && drivers.emissionDriver.high > 1.99)
        }

        // On the GPU: next to an end the picture is that end's, though the two ends differ.
        var leaving = kintsugi, arriving = kintsugi
        leaving.material = Material.blend(kintsugi.material, driven.material, 0.001)
        arriving.material = Material.blend(kintsugi.material, driven.material, 0.999)
        let start = Self.render(kintsugi), end = Self.render(driven)
        #expect(Self.meanAbsDiff(start, end) > 0.02)
        #expect(Self.meanAbsDiff(start, Self.render(leaving)) < 0.004)
        #expect(Self.meanAbsDiff(end, Self.render(arriving)) < 0.004)
    }

    /// Two different sources can't mix (the shader reads one per channel): the source switches at
    /// 50 % while Min, Max, Low and High blend.
    @Test func differentDriverSourcesSwitchAtHalf() {
        var a = Material(), b = Material()
        a.metalDriver = MaterialDriver(source: .crease, rangeMin: 0, rangeMax: 0.4, low: 0, high: 0.2)
        b.metalDriver = MaterialDriver(source: .cavity, rangeMin: 1, rangeMax: 0.8, low: 0.4, high: 1)
        let below = Material.blend(a, b, 0.49).metalDriver, above = Material.blend(a, b, 0.51).metalDriver
        #expect(below.source == .crease && above.source == .cavity)
        #expect(below.amount == 1 && above.amount == 1)
        for (x, y) in [(below.rangeMin, above.rangeMin), (below.rangeMax, above.rangeMax), (below.low, above.low), (below.high, above.high)] {
            #expect(abs(x - y) < 0.03)
        }
    }

    /// Driven at one end only, the glow has that end's color from the start, not a tint of the
    /// color stored, unseen, at the other.
    @Test func aDrivenGlowKeepsItsColourWhileFading() {
        var glowing = Material(), plain = Material()
        glowing.emissionDriver.source = .cavity
        glowing.emissionDriverColour = [1, 0, 0]
        plain.emissionDriverColour = [0, 0, 1]
        for t in [0.001, 0.5, 0.999] {
            #expect(Material.blend(plain, glowing, t).emissionDriverColour == [1, 0, 0])
            #expect(Material.blend(glowing, plain, t).emissionDriverColour == [1, 0, 0])
        }
    }
}
