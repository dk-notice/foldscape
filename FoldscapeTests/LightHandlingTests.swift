import Foundation
import Testing
@testable import Foldscape

/// Step 23b: every light on the light ball, picked and moved like the sun, named in plain words,
/// and seen alone with Solo.
@Suite(.tags(.model))
@MainActor
struct LightHandlingTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    /// The tilted default camera, the switch on and off: a ball point gives back the same point.
    @Test(arguments: [false, true])
    func anExtraLightGoesWhereTheBallSays(follows: Bool) {
        var camera = SceneModel().camera
        camera.orbit(yawBy: 35, pitchBy: 0)
        var light = Light()
        light.followsCamera = follows
        for inView: SIMD3<Double> in [[0.6, 0.3, 0.74], [-0.5, 0.2, -0.84], [0, 0, 1], [0.99, 0, -0.14]] {
            let unit = normalize(inView)
            light.setInView(unit, of: camera)
            #expect(isClose(light.inView(of: camera), unit))
        }
    }

    @Test func aHeadlightIsStraightOnAndNamedAtTheCamera() {
        let camera = SceneModel().camera
        #expect(Light.headlight.inView(of: camera) == [0, 0, 1])
        #expect(Light.headlight.placeName(seenFrom: camera) == "At the camera")
    }

    /// The Light tab and the light ball's VoiceOver text share one name (step 27a: the ball said "Light 1").
    @Test func aHeadlightIsCalledAHeadlight() {
        var lighting = Lighting()
        lighting.lights = [Light.headlight]
        let camera = SceneModel().camera
        #expect(lighting.describe(.extra(0), seenFrom: camera) == "Headlight 1: at the camera")
        #expect(lighting.describe(.extra(2), seenFrom: camera) == "Light 3")
        #expect(lighting.describe(.sun, seenFrom: camera).hasPrefix("Sun: "))
    }

    @Test(arguments: [
        (SIMD3<Double>(0, 0, 1), "Straight on"),
        (SIMD3<Double>(0, 0, -1), "Directly behind"),
        (SIMD3<Double>(0, 1, 0), "Straight above"),
        (SIMD3<Double>(-0.6, 0.6, 0.53), "Upper left, in front"),
        (SIMD3<Double>(0.6, -0.6, -0.53), "Lower right, behind"),
        (SIMD3<Double>(0.9, 0.1, 0.42), "Right, in front"),
        (SIMD3<Double>(0.1, 0.9, -0.42), "Above, behind"),
        (SIMD3<Double>(-0.95, -0.1, 0.02), "Left"),
        (SIMD3<Double>(0.3, 0.3, 0.9), "Nearly straight on"),
        (SIMD3<Double>(-0.3, 0.3, -0.9), "Nearly behind"),
        (SIMD3<Double>(-0.95, -0.1, 0.1), "Left, in front"),
    ])
    func namesSayWhereTheLightIs(inView: SIMD3<Double>, name: String) {
        #expect(Light.placeName(inView: normalize(inView)) == name)
    }

    /// The default sun, seen from the default camera: behind the shape, to the upper left.
    @Test func theDefaultSunsNameMatchesTheBall() {
        let scene = SceneModel()
        let v = scene.lighting.sun.inView(of: scene.camera)
        let name = scene.lighting.sun.placeName(seenFrom: scene.camera)
        #expect(name.contains(v.z < 0 ? "behind" : "front"))
        #expect(name.lowercased().contains(v.x < 0 ? "left" : "right"))
    }

    @Test func soloKeepsOnlyTheChosenLight() {
        var lighting = Lighting()
        lighting.lights = [Light.fill(for: lighting), Light.headlight]
        lighting.fog.isShown = true
        let sunAlone = lighting.soloed(.sun)
        #expect(sunAlone.sunBrightness == lighting.sunBrightness && sunAlone.skyBrightness == 0)
        #expect(sunAlone.fog.isShown == false, "fog takes the dark sky's colour: it would black things out")
        #expect(sunAlone.lights.allSatisfy { $0.brightness == 0 })
        let headlightAlone = lighting.soloed(.extra(1))
        #expect(headlightAlone.sunBrightness == 0 && headlightAlone.skyBrightness == 0)
        #expect(headlightAlone.lights.map(\.brightness) == [0, Light.headlight.brightness])
        #expect(headlightAlone.lights.map(\.kind) == lighting.lights.map(\.kind))
    }

    /// Solo is a viewing choice: only the window's picture changes, never the scene, its undo,
    /// what a final render or a preset gets (`shownScene`).
    @Test func soloOnlyChangesThePicture() {
        undoManager.asOneEvent { state.addLight() }
        let scene = state.scene
        state.viewport.solosLight = true
        #expect(state.scene == scene && state.shownScene == scene)
        #expect(state.pictureScene.lighting == scene.lighting.soloed(.extra(0)))
        #expect(undoManager.undoActionName == "Add Light")
        state.viewport.solosLight = false
        #expect(state.pictureScene == scene)
    }

    /// A drag in the picture with Move: Light moves the picked extra light in camera view space,
    /// as one undo step, and leaves the sun alone.
    @Test func draggingMovesThePickedLight() {
        undoManager.asOneEvent { state.addLight() }
        let before = state.scene.lighting
        let camera = state.scene.camera
        #expect(state.draggableLight == .extra(0))
        let fromBehind = state.isBehindScene(.extra(0))
        let beforeInView = before.lights[0].inView(of: camera)
        state.moveLight(.extra(0), right: 10, up: 0, fromBehind: fromBehind)
        state.moveLight(.extra(0), right: 10, up: 5, fromBehind: fromBehind)
        let moved = state.shownScene.lighting
        let afterInView = moved.lights[0].inView(of: camera)
        #expect(afterInView.y > beforeInView.y)  // the picture follows in view space
        #expect(afterInView.x > beforeInView.x)
        undoManager.asOneEvent { state.commitMovingLight() }
        #expect(undoManager.undoActionName == "Move Light")
        #expect(state.scene.lighting.sun == before.sun)
        #expect(state.scene.lighting.lights[0] == moved.lights[0])
        undoManager.undo()
        #expect(state.scene.lighting == before)
    }

    /// A headlight sits at the camera: picked, it has no draggable light direction.
    @Test func aPickedHeadlightCantBeDragged() {
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.shownLight == .extra(0))
        #expect(state.draggableLight == nil)
        state.viewport.selectedLight = .sun
        #expect(state.draggableLight == .sun)
    }

    @Test func aBallDragOfAnExtraLightIsOneUndoStep() {
        undoManager.asOneEvent { state.addLight() }
        let before = state.scene.lighting
        let target = normalize(SIMD3<Double>(-0.4, 0.2, 0.9))
        undoManager.asOneEvent {
            state.placeLight(.extra(0), inView: normalize([0.3, 0.5, 0.8]))
            state.placeLight(.extra(0), inView: target)
            state.commitMovingLight()
        }
        #expect(state.scene.lighting.sun == before.sun)
        #expect(isClose(state.scene.lighting.lights[0].inView(of: state.scene.camera), target))
        undoManager.undo()
        #expect(state.scene.lighting == before)
    }

    @Test func flippingAnExtraLightMirrorsIt() {
        undoManager.asOneEvent { state.addLight() }
        let camera = state.scene.camera
        let before = state.scene.lighting.lights[0].inView(of: camera)
        undoManager.asOneEvent { state.flipLight(.extra(0)) }
        #expect(isClose(state.scene.lighting.lights[0].inView(of: camera), [before.x, before.y, -before.z]))
        #expect(undoManager.undoActionName.hasPrefix("Light 1"))
    }

    /// The shown light falls back when the picked one goes: to the last extra light, then the sun.
    @Test func theShownLightFallsBack() {
        undoManager.asOneEvent { state.addLight() }
        undoManager.asOneEvent { state.addLight() }
        #expect(state.shownLight == .extra(1))
        undoManager.undo()
        #expect(state.shownLight == .extra(0))
        undoManager.undo()
        #expect(state.shownLight == .sun)
    }
}
