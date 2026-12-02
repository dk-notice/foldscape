import Foundation
import Testing
@testable import Foldscape

/// Step 21b: the light ball, which places the sun in the camera's terms (`Lighting.sunInView`).
@MainActor
struct LightBallTests {
    let state = AppState(presetLibrary: PresetLibrary(
        builtInFolder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets"),
        userFolder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets")))
    let undoManager = UndoManager()

    init() {
        undoManager.groupsByEvent = false
        state.undoManager = undoManager
    }

    private func asOneEvent(_ edit: () -> Void) {
        undoManager.beginUndoGrouping()
        edit()
        undoManager.endUndoGrouping()
    }

    private static func isClose(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool {
        let d = a - b
        return (d * d).sum() < 1e-18
    }

    /// The default camera is tilted 24° down, so this covers the tilt; both switch settings.
    @Test(arguments: [false, true])
    func placingTheSunPutsItWhereTheBallSays(follows: Bool) {
        let camera = SceneModel().camera
        var lighting = Lighting()
        lighting.sunFollowsCamera = follows
        for inView: SIMD3<Double> in [[0.6, 0.3, 0.74], [-0.5, 0.2, -0.84], [0, 0, 1], [0.99, 0, -0.14]] {
            let unit = normalize(inView)
            lighting.setSunInView(unit, of: camera)
            #expect(lighting.sunFollowsCamera == follows)
            #expect(Self.isClose(lighting.sunInView(of: camera), unit))
        }
    }

    @Test func readingAndPlacingBackChangesNothing() {
        var scene = SceneModel()
        scene.camera.orbit(yawBy: 40, pitchBy: -30)
        var lighting = scene.lighting
        lighting.setSunInView(lighting.sunInView(of: scene.camera), of: scene.camera)
        #expect(abs(lighting.sunAzimuth - scene.lighting.sunAzimuth) < 1e-9)
        #expect(abs(lighting.sunElevation - scene.lighting.sunElevation) < 1e-9)
    }

    /// Right on the ball is the picture's right, up is up, the middle lights straight on.
    @Test func ballDirectionsMeanWhatTheyShow() {
        var camera = SceneModel().camera
        camera.pitch = 0
        var lighting = Lighting()
        lighting.sunFollowsCamera = true
        lighting.setSunInView([0, 0, 1], of: camera)
        #expect(abs(lighting.sunAzimuth) < 1e-9 && abs(lighting.sunElevation) < 1e-9)  // behind the camera
        lighting.setSunInView([1, 0, 0], of: camera)
        #expect(abs(lighting.sunAzimuth - 90) < 1e-9)
        lighting.setSunInView([0, 1, 0], of: camera)
        #expect(abs(lighting.sunElevation - 90) < 1e-9)
        #expect(abs(lighting.sunAzimuth - 90) < 1e-9)  // straight up keeps the azimuth it had
    }

    @Test func aBallDragIsOneUndoStep() {
        let before = state.scene.lighting
        asOneEvent {
            state.placeLight(.sun, inView: normalize([0.3, 0.5, 0.8]))
            state.placeLight(.sun, inView: normalize([-0.4, 0.2, 0.9]))
            state.commitMovingLight()
        }
        #expect(state.scene.lighting != before)
        #expect(Self.isClose(state.scene.lighting.sunInView(of: state.scene.camera), normalize([-0.4, 0.2, 0.9])))
        undoManager.undo()
        #expect(state.scene.lighting == before)
    }

    @Test func flippingMirrorsTheSunFrontToBack() {
        let camera = state.scene.camera
        let before = state.scene.lighting.sunInView(of: camera)
        asOneEvent { state.flipLight(.sun) }
        let after = state.scene.lighting.sunInView(of: camera)
        #expect(Self.isClose(after, [before.x, before.y, -before.z]))
        undoManager.undo()
        #expect(Self.isClose(state.scene.lighting.sunInView(of: camera), before))
    }
}
