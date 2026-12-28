import SwiftUI
import Testing
@testable import Foldscape

/// Collapsed section status pills (`InspectorStatus`) and disclosure helpers (`InspectorDisclosure`):
/// resting defaults stay quiet and active or modified
/// sections show concise labels.
@Suite(.tags(.model))
struct InspectorStatusTests {
    @Test func defaultSceneSectionsHaveNoCollapsedStatus() {
        let scene = SceneModel()
        #expect(InspectorStatus.fractal(scene.fractal) == nil)
        #expect(InspectorStatus.baseShape(scene.fractal) == nil)
        #expect(InspectorStatus.cutout(scene.fractal.cutout) == nil)
        #expect(InspectorStatus.slice4D(scene.fractal.slice4D) == nil)
        #expect(InspectorStatus.folds(scene.fractal) == nil)
        #expect(InspectorStatus.foldTransforms(scene.fractal) == nil)
        #expect(InspectorStatus.schedule(scene.fractal) == nil)
        #expect(InspectorStatus.placement(scene.placement) == nil)
        #expect(InspectorStatus.palette(scene.material) == nil)
        #expect(InspectorStatus.colorMapping(scene.material) == nil)
        #expect(InspectorStatus.upwardTint(scene.material) == nil)
        #expect(InspectorStatus.colour(scene.material) == nil)
        #expect(InspectorStatus.finish(scene.material) == nil)
        #expect(InspectorStatus.lights(scene.lighting) == nil)
        #expect(InspectorStatus.sky(scene.lighting) == nil)
        #expect(InspectorStatus.fog(scene.lighting.fog) == nil)
        #expect(InspectorStatus.ground(scene.ground) == nil)
        #expect(InspectorStatus.camera(scene.camera) == nil)
        #expect(InspectorStatus.lens(scene.lens) == nil)
        #expect(InspectorStatus.tone(scene.post) == nil)
        #expect(InspectorStatus.grade(scene.post) == nil)
        #expect(InspectorStatus.toneCurve(scene.post) == nil)
        #expect(InspectorStatus.bloom(scene.post) == nil)
        #expect(InspectorStatus.optics(scene.post) == nil)
        #expect(InspectorStatus.grain(scene.post) == nil)
    }

    @Test func activeAndModifiedSectionsReportStatus() throws {
        var scene = SceneModel()
        scene.fractal.foldSmoothness = 0.2
        #expect(InspectorStatus.fractal(scene.fractal) == "Soft")

        scene.fractal.shape.kind = .ring
        #expect(InspectorStatus.baseShape(scene.fractal) == "Ring")

        scene.fractal.cutout.kind = .slice
        #expect(InspectorStatus.cutout(scene.fractal.cutout) == "Slice")

        scene.fractal.slice4D.isEnabled = true
        scene.fractal.slice4D.foldAngle = 45
        #expect(InspectorStatus.slice4D(scene.fractal.slice4D) == "45°")

        // Mid-fold on default Icosahedral planes is Fold Transforms' to report; Folds stays quiet.
        var midFold = SceneModel().fractal
        midFold.foldsTwice = true
        #expect(InspectorStatus.foldTransforms(midFold) == "Repeat all")
        #expect(InspectorStatus.folds(midFold) == nil)
        midFold.midFoldSplit = 2
        #expect(InspectorStatus.foldTransforms(midFold) == "Split 2")
        midFold.mengerFold = true
        #expect(InspectorStatus.folds(midFold) == "Menger")

        scene.fractal = scene.fractal.withSymmetry(.octahedral, centreAt: .vertex)
        #expect(InspectorStatus.folds(scene.fractal) == "Octahedral")

        // The count the open section shows: After counts main iterations, and is kept when
        // there are fewer iterations than that.
        scene.fractal.schedule.isEnabled = true
        #expect(InspectorStatus.schedule(scene.fractal) == "3 main · 9 detail")
        scene.fractal.schedule.startIteration = 4
        #expect(InspectorStatus.schedule(scene.fractal) == "4 main · 8 detail")
        scene.fractal.iterations = 3
        #expect(InspectorStatus.schedule(scene.fractal) == "3 main · 0 detail")
        #expect(scene.fractal.schedule.startIteration == 4)
        scene.fractal.iterations = 12

        scene.fractal.boxFold = true
        #expect(InspectorStatus.folds(scene.fractal) == "Box")
        scene.fractal.sphereFold = true
        #expect(InspectorStatus.folds(scene.fractal) == "Box · Sphere")

        var transformed = SceneModel().fractal
        transformed.preTransform.rotation.x = 12
        #expect(InspectorStatus.foldTransforms(transformed) == "Modified")
        scene.placement.size = 1.5
        #expect(InspectorStatus.placement(scene.placement) == "Modified")

        // Adding glow to the default palette (or a plain preset) reports "Glowing", not its name.
        var glowingDefault = SceneModel().material
        glowingDefault.gradientEmissions[0] = 3.0
        #expect(InspectorStatus.palette(glowingDefault) == "Glowing")

        scene.material.applyGradientSet(.carmine)
        #expect(InspectorStatus.palette(scene.material) == "Carmine")
        scene.material.gradientEmissions[1] = 2.0
        #expect(InspectorStatus.palette(scene.material) == "Glowing")
        scene.material.gradientEmissions[1] = 0
        scene.material.gradientSource = .crease
        #expect(InspectorStatus.colorMapping(scene.material) == "Creases")
        #expect(InspectorStatus.colour(scene.material) == "Creases")
        scene.material.slopeAmount = 0.45
        #expect(InspectorStatus.upwardTint(scene.material) == "45%")

        // Glitter smoothing alone on Chalk reports "Modified" on Finish and nothing on Material
        // (never "Chalk"), and Brushed Steel matches before Metal, whose finish it shares.
        var glitterOnly = SceneModel().material
        glitterOnly.glitterSmoothing = 0.4
        #expect(InspectorStatus.finish(glitterOnly) == "Modified")
        #expect(InspectorStatus.material(glitterOnly) == nil)

        let steelMaterial = SceneModel().material.applying(.brushedSteel)
        #expect(InspectorStatus.material(steelMaterial) == "Brushed Steel")
        #expect(InspectorStatus.material(SceneModel().material.applying(.metal)) == "Metal")
        #expect(InspectorStatus.material(SceneModel().material.applying(.frostedGlass)) == "Frosted Glass")

        scene.material.coat = 0.4
        #expect(InspectorStatus.finish(scene.material) == "Coated")

        // The sections split from Finish in step 70-2a each speak for their own settings.
        var surface = SceneModel().material
        #expect(InspectorStatus.texture(surface) == nil && InspectorStatus.lightThrough(surface) == nil)
        #expect(InspectorStatus.materialMask(surface) == nil)
        #expect(InspectorStatus.emission(surface, emissiveMultiplier: 1) == nil)
        surface.bumpPattern = .strata
        #expect(InspectorStatus.texture(surface) == "Modified")
        surface.bump = 0.5
        #expect(InspectorStatus.texture(surface) == "Strata")
        #expect(InspectorStatus.finish(surface) == nil, "a texture is not a finish")
        surface.translucency = 0.2
        surface.subsurface = 0.5
        #expect(InspectorStatus.lightThrough(surface) == "Backlight · Subsurface")
        var everyEffect = surface
        everyEffect.transmission = 0.1
        #expect(InspectorStatus.lightThrough(everyEffect) == "All three")
        surface.metalDriver.source = .cavity
        surface.coatDriver.source = .curvature
        #expect(InspectorStatus.materialMask(surface) == "Metal · Coat")
        surface.emissionDriver.source = .crease
        #expect(InspectorStatus.emission(surface, emissiveMultiplier: 1) == "Creases")
        #expect(InspectorStatus.emission(surface, emissiveMultiplier: 0) == "Muted")
        #expect(InspectorStatus.materialMask(surface) == "Metal · Coat", "Emission has its own section")
        surface.mask.source = .veining
        #expect(InspectorStatus.materialMask(surface) == "Veining", "the mask's source comes before the own patterns")

        scene.lighting.lights.append(Light.headlight)
        #expect(InspectorStatus.lights(scene.lighting) == "2 lights")
        // Only lights that shine are counted (step 71b-1).
        var dimmed = scene.lighting
        dimmed.lights[0].isOn = false
        #expect(InspectorStatus.lights(dimmed) == "1 light")
        dimmed.lights = []
        dimmed.sunIsOn = false
        #expect(InspectorStatus.lights(dimmed) == "Sun off")

        scene.lighting.skyBrightness = 0
        #expect(InspectorStatus.sky(scene.lighting) == "Black")
        var switchedOff = Lighting()
        switchedOff.skyIsOn = false
        switchedOff.emissiveIsOn = false
        #expect(InspectorStatus.sky(switchedOff) == "Off")
        #expect(InspectorStatus.globalLight(switchedOff) == "Emissive off")

        // Step 71-1's sections: a mood is named only while the lighting still matches it, the
        // backdrop only while it is a separate one, and Global by its bounces first.
        var mooded = scene.lighting.applying(LightingMood.all[0])
        #expect(InspectorStatus.mood(mooded) == LightingMood.all[0].name)
        mooded.sun.brightness += 1
        #expect(InspectorStatus.mood(mooded) == nil)
        #expect(InspectorStatus.backdrop(scene.lighting) == nil)
        scene.lighting.backgroundBrightness = 0.5
        #expect(InspectorStatus.backdrop(scene.lighting) == nil, "its values alone don't show")
        scene.lighting.separateBackground = true
        #expect(InspectorStatus.backdrop(scene.lighting) == "Separate")
        scene.lighting.backgroundBrightness = 0
        #expect(InspectorStatus.backdrop(scene.lighting) == "Black")
        #expect(InspectorStatus.globalLight(scene.lighting) == nil)
        scene.lighting.emissiveMultiplier = 2
        #expect(InspectorStatus.globalLight(scene.lighting) == "Modified")
        scene.lighting.bounces = 5
        #expect(InspectorStatus.globalLight(scene.lighting) == "5 bounces")

        scene.lighting.fog.isShown = true
        scene.lighting.fog.distance = 8
        #expect(InspectorStatus.fog(scene.lighting.fog) == "d 8")
        // A close-up's thick fog still reads as a number, not "d 0" (step 71-3).
        scene.lighting.fog.distance = 0.03
        #expect(InspectorStatus.fog(scene.lighting.fog) == "d 0.03")
        scene.lighting.fog.distance = 137.4
        #expect(InspectorStatus.fog(scene.lighting.fog) == "d 140")

        scene.ground.isShown = true
        scene.ground.roughness = 0.05
        #expect(InspectorStatus.ground(scene.ground) == "Mirror")
        scene.ground.ripples = 0.1
        #expect(InspectorStatus.ground(scene.ground) == "Rippled")

        scene.camera.fieldOfView = 60
        #expect(InspectorStatus.camera(scene.camera) == "FOV 60°")

        scene.lens.aperture = 0.01
        #expect(InspectorStatus.lens(scene.lens) == "1%")

        // Near-zero exposure has no stray sign.
        scene.post.exposure = -0.02
        #expect(InspectorStatus.tone(scene.post) == "0 EV")
        scene.post.exposure = 1.5
        let formattedExposure = (1.5).formatted(.number.precision(.fractionLength(0...1)))
        #expect(InspectorStatus.tone(scene.post) == "+\(formattedExposure) EV")
        // Each Post section speaks for its own settings only.
        #expect(InspectorStatus.grade(scene.post) == nil && InspectorStatus.bloom(scene.post) == nil)
        scene.post.exposure = SceneModel().post.exposure
        scene.post.toneMap = .filmic
        #expect(InspectorStatus.tone(scene.post) == "Filmic")
        scene.post.bloomRadius = 0.8
        #expect(InspectorStatus.bloom(scene.post) == "Modified")
        scene.post.bloom = 0.25
        #expect(InspectorStatus.bloom(scene.post) == (0.25).formatted(.number.precision(.fractionLength(0...2))))
        scene.post.vignette = 1
        #expect(InspectorStatus.optics(scene.post) == "On")
        scene.post.grain = 0.02
        #expect(InspectorStatus.grain(scene.post) == "2%")
        scene.post.grade.red.gain = 1.03
        #expect(InspectorStatus.grade(scene.post) == "Modified")
        scene.post.curve.all.midtones = 0.6
        #expect(InspectorStatus.toneCurve(scene.post) == "Active")
    }

    @MainActor @Test func disclosureExpansionFollowsChoiceFilterAndAnimation() {
        typealias Disclosure = InspectorDisclosure<EmptyView>
        #expect(Disclosure.shouldExpand(userExpanded: false, filtersInspector: false, anyAnimated: false) == false)
        #expect(Disclosure.shouldExpand(userExpanded: true, filtersInspector: false, anyAnimated: false))
        #expect(Disclosure.shouldExpand(userExpanded: false, filtersInspector: false, anyAnimated: true))
        #expect(Disclosure.shouldExpand(userExpanded: true, filtersInspector: true, anyAnimated: false) == false)
        #expect(Disclosure.shouldExpand(userExpanded: false, filtersInspector: true, anyAnimated: true))
    }
}
