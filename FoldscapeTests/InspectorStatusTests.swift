import SwiftUI
import Testing
@testable import Foldscape

/// Collapsed section status pills (`InspectorStatus`) and disclosure helpers (`InspectorDisclosure`,
/// `Inspector.cameraCoordinatesSummary`): resting defaults stay quiet and active or modified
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
        #expect(InspectorStatus.post(scene.post) == nil)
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

        // Glitter smoothing alone on Chalk reports "Modified" (never "Chalk"), and Brushed Steel
        // matches before Brushed Metal.
        var glitterOnly = SceneModel().material
        glitterOnly.glitterSmoothing = 0.4
        #expect(InspectorStatus.finish(glitterOnly) == "Modified")

        let brushedSteel = try #require(MaterialPreset.metals.first { $0.name == "Brushed Steel" })
        let steelMaterial = SceneModel().material.applying(brushedSteel)
        #expect(InspectorStatus.finish(steelMaterial) == "Brushed Steel")

        scene.material.coat = 0.4
        #expect(InspectorStatus.finish(scene.material) == "Coated")

        scene.lighting.lights.append(Light.headlight)
        #expect(InspectorStatus.lights(scene.lighting) == "2 lights")

        scene.lighting.skyBrightness = 0
        #expect(InspectorStatus.sky(scene.lighting) == "Black")

        scene.lighting.fog.isShown = true
        scene.lighting.fog.distance = 8
        #expect(InspectorStatus.fog(scene.lighting.fog) == "d 8")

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
        #expect(InspectorStatus.post(scene.post) == "0 EV")
        scene.post.exposure = 1.5
        let formattedExposure = (1.5).formatted(.number.precision(.fractionLength(0...1)))
        #expect(InspectorStatus.post(scene.post) == "+\(formattedExposure) EV")
    }

    @MainActor @Test func disclosureExpansionAndCameraSummaryNormalizeValues() {
        typealias Disclosure = InspectorDisclosure<EmptyView>
        #expect(Disclosure.shouldExpand(userExpanded: false, filtersInspector: false, anyAnimated: false) == false)
        #expect(Disclosure.shouldExpand(userExpanded: true, filtersInspector: false, anyAnimated: false))
        #expect(Disclosure.shouldExpand(userExpanded: false, filtersInspector: false, anyAnimated: true))
        #expect(Disclosure.shouldExpand(userExpanded: true, filtersInspector: true, anyAnimated: false) == false)
        #expect(Disclosure.shouldExpand(userExpanded: false, filtersInspector: true, anyAnimated: true))

        var camera = OrbitCamera()
        camera.distance = 5.6
        camera.yaw = -0.1
        camera.pitch = 20.2
        let formattedDistance = (5.6).formatted(.number.precision(.significantDigits(1...3)))
        #expect(Inspector.cameraCoordinatesSummary(camera) == "\(formattedDistance) · 0° / 20°")
    }
}
