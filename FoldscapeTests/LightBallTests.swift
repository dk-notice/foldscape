import Foundation
import SwiftUI
import Testing
@testable import Foldscape

/// Step 21b: the light ball, which places the sun in the camera's terms (`Light.inView`).
@Suite(.tags(.model))
@MainActor
struct LightBallTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    /// The default camera is tilted 24° down, so this covers the tilt; both switch settings.
    @Test(arguments: [false, true])
    func placingTheSunPutsItWhereTheBallSays(follows: Bool) {
        let camera = SceneModel().camera
        var lighting = Lighting()
        lighting.sunFollowsCamera = follows
        for inView: SIMD3<Double> in [[0.6, 0.3, 0.74], [-0.5, 0.2, -0.84], [0, 0, 1], [0.99, 0, -0.14]] {
            let unit = normalize(inView)
            lighting.sun.setInView(unit, of: camera)
            #expect(lighting.sunFollowsCamera == follows)
            #expect(isClose(lighting.sun.inView(of: camera), unit))
        }
    }

    @Test func readingAndPlacingBackChangesNothing() {
        var scene = SceneModel()
        scene.camera.orbit(yawBy: 40, pitchBy: -30)
        var lighting = scene.lighting
        lighting.sun.setInView(lighting.sun.inView(of: scene.camera), of: scene.camera)
        #expect(abs(lighting.sunAzimuth - scene.lighting.sunAzimuth) < 1e-9)
        #expect(abs(lighting.sunElevation - scene.lighting.sunElevation) < 1e-9)
    }

    /// Right on the ball is the picture's right, up is up, the middle lights straight on.
    @Test func ballDirectionsMeanWhatTheyShow() {
        var camera = SceneModel().camera
        camera.pitch = 0
        var lighting = Lighting()
        lighting.sunFollowsCamera = true
        lighting.sun.setInView([0, 0, 1], of: camera)
        #expect(abs(lighting.sunAzimuth) < 1e-9 && abs(lighting.sunElevation) < 1e-9)  // behind the camera
        lighting.sun.setInView([1, 0, 0], of: camera)
        #expect(abs(lighting.sunAzimuth - 90) < 1e-9)
        lighting.sun.setInView([0, 1, 0], of: camera)
        #expect(abs(lighting.sunElevation - 90) < 1e-9)
        #expect(abs(lighting.sunAzimuth - 90) < 1e-9)  // straight up keeps the azimuth it had
    }

    @Test func aBallDragIsOneUndoStep() {
        let before = state.scene.lighting
        undoManager.asOneEvent {
            state.placeLight(.sun, inView: normalize([0.3, 0.5, 0.8]))
            state.placeLight(.sun, inView: normalize([-0.4, 0.2, 0.9]))
            state.commitMovingLight()
        }
        #expect(state.scene.lighting != before)
        #expect(isClose(state.scene.lighting.sun.inView(of: state.scene.camera), normalize([-0.4, 0.2, 0.9])))
        undoManager.undo()
        #expect(state.scene.lighting == before)
    }

    @Test func flippingMirrorsTheSunFrontToBack() {
        let camera = state.scene.camera
        let before = state.scene.lighting.sun.inView(of: camera)
        undoManager.asOneEvent { state.flipLight(.sun) }
        let after = state.scene.lighting.sun.inView(of: camera)
        #expect(isClose(after, [before.x, before.y, -before.z]))
        undoManager.undo()
        #expect(isClose(state.scene.lighting.sun.inView(of: camera), before))
    }

    /// Bug (2026-12-02): a light dragged from behind past the rim came back in front. At the rim
    /// its depth is −0, which `< 0` reads as the front.
    @Test func aDragPastTheRimAndBackStaysOnItsSide() {
        for start: SIMD3<Double> in [[0.3, 0.2, -0.93], [0.3, 0.2, 0.93]] {
            var drag = LightBall.Drag(.sun, from: start)
            drag.move(toX: 1.5, y: 0.4)  // past the rim
            drag.move(toX: 1, y: 0)  // exactly on it
            drag.move(toX: 0.4, y: 0.1)  // back inside
            #expect(drag.inView.z.sign == start.z.sign)
        }
    }

    /// A light let go past the rim stays a hair inside it, so the next drag finds its side.
    @Test func aLightLetGoPastTheRimKeepsItsSide() {
        let camera = state.scene.camera
        for side in [-1.0, 1.0] {
            var drag = LightBall.Drag(.sun, from: [0, 0, side])
            drag.move(toX: 0, y: -2)
            state.placeLight(.sun, inView: drag.inView)
            state.commitMovingLight()
            let back = state.scene.lighting.sun.inView(of: camera)
            #expect(back.z * side > 0.005)
            #expect(LightBall.Drag(.sun, from: back).side == side)
        }
    }

    // MARK: Live-lit shading, Front / Rim toggle (step 52c), and the disclosure rule

    @Test func liveShadingLightsTheSideFacingAFrontLight() {
        let shading = LightBall.Shading(
            lights: [LightBall.Shading.LightInput(
                inView: normalize([0.75, 0.25, 0.61]),
                colour: [1, 1, 1],
                brightness: 2.6,
                isHeadlight: false
            )],
            skyHorizon: [0, 0, 0],
            skyZenith: [0, 0, 0],
            skyBrightness: 0
        )
        let lit = shading.srgbColour(atX: 0.6, y: 0.2)
        let shadow = shading.srgbColour(atX: -0.6, y: -0.2)
        #expect(lit.x > shadow.x + 0.3)
        #expect(lit.x <= 1 && shadow.x >= 0)
    }

    @Test func liveShadingTracesARimEdgeForALightBehindTheShape() {
        let shading = LightBall.Shading(
            lights: [LightBall.Shading.LightInput(
                inView: [0, 0, -1],
                colour: [1, 0.9, 0.7],
                brightness: 3.0,
                isHeadlight: false
            )],
            skyHorizon: [0, 0, 0],
            skyZenith: [0, 0, 0],
            skyBrightness: 0
        )
        let center = shading.srgbColour(atX: 0, y: 0)
        let rim = shading.srgbColour(atX: 0.95, y: 0)
        #expect(rim.x > center.x + 0.2)
    }

    @Test func liveShadingReflectsLightColourAndSkyTint() throws {
        let warm = LightBall.Shading(
            lights: [LightBall.Shading.LightInput(
                inView: [0, 0, 1],
                colour: [1.0, 0.5, 0.1],
                brightness: 2.5,
                isHeadlight: false
            )],
            skyHorizon: [0, 0, 0],
            skyZenith: [0, 0, 0],
            skyBrightness: 0
        )
        let warmCenter = warm.srgbColour(atX: 0, y: 0)
        #expect(warmCenter.x > warmCenter.z + 0.3)

        let coolSky = LightBall.Shading(
            lights: [],
            skyHorizon: [0.2, 0.4, 0.9],
            skyZenith: [0.1, 0.3, 0.9],
            skyBrightness: 1.0
        )
        let darkSky = LightBall.Shading(
            lights: [],
            skyHorizon: [0.2, 0.4, 0.9],
            skyZenith: [0.1, 0.3, 0.9],
            skyBrightness: 0
        )
        let skySample = coolSky.srgbColour(atX: 0, y: 0)
        let darkSample = darkSky.srgbColour(atX: 0, y: 0)
        #expect(skySample.z > skySample.x + 0.15)
        #expect(skySample.z > darkSample.z + 0.2)

        let image = try #require(coolSky.makeImage(size: 32))
        #expect(image.width == 32 && image.height == 32)
    }

    @Test func setLightSideSwitchesBetweenFrontAndRimAndHandlesSideOn() {
        let camera = state.scene.camera
        // Start explicitly on the front hemisphere.
        var lighting = state.scene.lighting
        lighting.sun.setInView(normalize([0.4, 0.3, 0.85]), of: camera)
        state.scene.lighting = lighting

        // Asking for Front again is a no-op with no undo entry.
        state.setLightSide(.sun, behind: false)
        #expect(undoManager.canUndo == false)

        // Switching to Rim mirrors depth in one undo step.
        undoManager.asOneEvent { state.setLightSide(.sun, behind: true) }
        #expect(state.scene.lighting.sun.inView(of: camera).z < -0.5)
        #expect(undoManager.undoActionName == "Sun Behind")
        undoManager.undo()
        #expect(state.scene.lighting.sun.inView(of: camera).z > 0.5)

        // Exact side-on light (z == 0) still responds to both Rim and Front cleanly.
        var sideOn = state.scene.lighting
        sideOn.sun.setInView([1, 0, 0], of: camera)
        state.scene.lighting = sideOn
        undoManager.asOneEvent { state.setLightSide(.sun, behind: true) }
        #expect(state.scene.lighting.sun.inView(of: camera).z < -0.005)
        undoManager.asOneEvent { state.setLightSide(.sun, behind: false) }
        #expect(state.scene.lighting.sun.inView(of: camera).z > 0.005)
    }

    /// The rule every collapsible group in a section shares (Camera's Coordinates, Folds'
    /// Mirror Planes). It was tested through the light's Angles group until step 71-1 put
    /// Azimuth and Elevation on tiles.
    @Test func aDisclosureAutoOpensWhenFilteredOrAnimated() {
        typealias Disclosure = InspectorDisclosure<EmptyView>
        #expect(Disclosure.shouldExpand(userExpanded: false, filtersInspector: false, anyAnimated: false) == false)
        #expect(Disclosure.shouldExpand(userExpanded: true, filtersInspector: false, anyAnimated: false) == true)
        #expect(Disclosure.shouldExpand(userExpanded: false, filtersInspector: false, anyAnimated: true) == true)
        #expect(Disclosure.shouldExpand(userExpanded: false, filtersInspector: true, anyAnimated: false) == false)
        #expect(Disclosure.shouldExpand(userExpanded: true, filtersInspector: true, anyAnimated: false) == false)
        #expect(Disclosure.shouldExpand(userExpanded: false, filtersInspector: true, anyAnimated: true) == true)
    }
}
