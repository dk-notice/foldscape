import SwiftUI
import Testing
@testable import Foldscape

/// Collapsed section status pills (`InspectorStatus`) and disclosure helpers (`InspectorDisclosure`,
/// `Inspector.cameraCoordinatesSummary`): resting defaults stay quiet, active or modified sections
/// show concise labels, and `Post` never reacts to `Glow` alone.
@Suite(.tags(.model))
struct InspectorStatusTests {
    @Test func defaultSceneSectionsHaveNoCollapsedStatus() {
        let scene = SceneModel()
        #expect(InspectorStatus.fractal(scene.fractal) == nil)
        #expect(InspectorStatus.baseShape(scene.fractal) == nil)
        #expect(InspectorStatus.cutout(scene.fractal.cutout) == nil)
        #expect(InspectorStatus.slice4D(scene.fractal.slice4D) == nil)
        #expect(InspectorStatus.foldPlanes(scene.fractal) == nil)
        #expect(InspectorStatus.schedule(scene.fractal.schedule) == nil)
        #expect(InspectorStatus.boxAndSphereFolds(scene.fractal) == nil)
        #expect(InspectorStatus.preTransform(scene.fractal) == nil)
        #expect(InspectorStatus.postTransform(scene.fractal) == nil)
        #expect(InspectorStatus.placement(scene.placement) == nil)
        #expect(InspectorStatus.colour(scene.material) == nil)
        #expect(InspectorStatus.finish(scene.material) == nil)
        #expect(InspectorStatus.lights(scene.lighting) == nil)
        #expect(InspectorStatus.sky(scene.lighting) == nil)
        #expect(InspectorStatus.fog(scene.lighting.fog) == nil)
        #expect(InspectorStatus.ground(scene.ground) == nil)
        #expect(InspectorStatus.camera(scene.camera) == nil)
        #expect(InspectorStatus.lens(scene.lens) == nil)
        #expect(InspectorStatus.post(scene.post) == nil)
        #expect(InspectorStatus.glow(scene.post.glow) == nil)
    }

    @Test func activeAndModifiedSectionsReportStatus() throws {
        var scene = SceneModel()
        scene.fractal.foldSmoothness = 0.2
        #expect(InspectorStatus.fractal(scene.fractal) == "Smooth")

        scene.fractal.shape.kind = .ring
        #expect(InspectorStatus.baseShape(scene.fractal) == "Ring")

        scene.fractal.cutout.kind = .slice
        #expect(InspectorStatus.cutout(scene.fractal.cutout) == "Slice")

        scene.fractal.slice4D.isEnabled = true
        scene.fractal.slice4D.foldAngle = 45
        #expect(InspectorStatus.slice4D(scene.fractal.slice4D) == "45°")

        // Fold twice on default Icosahedral planes reports "Fold twice", not the default symmetry.
        var foldTwice = SceneModel().fractal
        foldTwice.foldsTwice = true
        #expect(InspectorStatus.foldPlanes(foldTwice) == "Fold twice")
        foldTwice.midFoldSplit = 2
        #expect(InspectorStatus.foldPlanes(foldTwice) == "Split 2")
        foldTwice.mengerFold = true
        #expect(InspectorStatus.foldPlanes(foldTwice) == "Menger")

        scene.fractal = scene.fractal.withSymmetry(.octahedral, centreAt: .vertex)
        #expect(InspectorStatus.foldPlanes(scene.fractal) == "Octahedral")

        scene.fractal.schedule.isEnabled = true
        #expect(InspectorStatus.schedule(scene.fractal.schedule) == "@3")
        scene.fractal.schedule.startIteration = 4
        scene.fractal.schedule.fold = .octahedral
        #expect(InspectorStatus.schedule(scene.fractal.schedule) == "@4 · Octahedral")

        scene.fractal.boxFold = true
        #expect(InspectorStatus.boxAndSphereFolds(scene.fractal) == "Box")
        scene.fractal.sphereFold = true
        #expect(InspectorStatus.boxAndSphereFolds(scene.fractal) == "Box · Sphere")

        scene.fractal.preTransform.rotation.x = 12
        scene.fractal.postTransform.translation.y = 0.2
        scene.placement.size = 1.5
        #expect(InspectorStatus.preTransform(scene.fractal) == "Modified")
        #expect(InspectorStatus.postTransform(scene.fractal) == "Modified")
        #expect(InspectorStatus.placement(scene.placement) == "Modified")

        scene.material.gradientAmount = 0
        #expect(InspectorStatus.colour(scene.material) == "Planes")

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

        // Glow alone must not mark Post as modified; near-zero exposure has no stray sign.
        scene.post.glow.isShown = true
        #expect(InspectorStatus.glow(scene.post.glow) != nil)
        #expect(InspectorStatus.post(scene.post) == nil)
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
