import Foundation
import Testing
@testable import Foldscape

/// Step 21b: the light ball, which places the sun in the camera's terms (`Light.inView`).
@MainActor
struct LightBallTests {
    let state = AppState(presetLibrary: .noPresets)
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
}
