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
        state.toggleSolo(.light(.extra(0)))
        #expect(state.scene == scene && state.shownScene == scene)
        #expect(state.pictureScene.lighting == scene.lighting.soloed(.extra(0)))
        #expect(undoManager.undoActionName == "Add Light")
        state.toggleSolo(.light(.extra(0)))
        #expect(state.pictureScene == scene)
    }

    /// Asked for alone, a light that is switched off is shown: a black picture would say
    /// nothing (step 71b-2a; it was black in step 71b-1).
    @Test func soloShowsALightThatIsSwitchedOff() {
        var lighting = Lighting()
        lighting.sunIsOn = false
        lighting.lights = [Light.fill(for: Lighting())]
        lighting.lights[0].isOn = false
        #expect(lighting.soloed(.sun).sun.effectiveBrightness == lighting.sunBrightness)
        let fillAlone = lighting.soloed(.extra(0))
        #expect(fillAlone.lights[0].effectiveBrightness == lighting.lights[0].brightness)
        #expect(fillAlone.sun.effectiveBrightness == 0)

        // The Sky and Emissive rows the same (step 71b-2b), and a light alone stays alone.
        lighting.skyIsOn = false
        lighting.emissiveIsOn = false
        #expect(lighting.soloed(.sky).effectiveSkyBrightness == lighting.skyBrightness)
        #expect(lighting.soloed(.emissive).effectiveEmissiveMultiplier == lighting.emissiveMultiplier)
        #expect(lighting.soloed(.sky).effectiveEmissiveMultiplier == 0)
        #expect(lighting.soloed(.emissive).effectiveSkyBrightness == 0)
    }

    /// The stack's Sky and Emissive rows solo too: the sky alone keeps its fog and backdrop,
    /// glowing surfaces alone are seen against black.
    @Test func soloOfTheSkyAndOfGlowingSurfaces() {
        var lighting = Lighting()
        lighting.lights = [Light.fill(for: lighting)]
        lighting.fog.isShown = true
        let sky = lighting.soloed(.sky)
        #expect(sky.sun.effectiveBrightness == 0 && sky.lights.allSatisfy { $0.brightness == 0 })
        #expect(sky.skyBrightness == lighting.skyBrightness && sky.emissiveMultiplier == 0)
        #expect(sky.fog.isShown && sky.backgroundBrightness == lighting.backgroundBrightness)
        let glow = lighting.soloed(.emissive)
        #expect(glow.sun.effectiveBrightness == 0 && glow.lights.allSatisfy { $0.brightness == 0 })
        #expect(glow.emissiveMultiplier == lighting.emissiveMultiplier)
        #expect(glow.skyBrightness == 0 && glow.backgroundBrightness == 0 && glow.fog.isShown == false)
        #expect(lighting.soloed(LightSource.light(.sun)) == lighting.soloed(LightChoice.sun))
    }

    /// Solo stays on until clicked again, one row at a time, and ends when its light goes:
    /// the lights after a removed one move up a place, so it would land on another light.
    @Test func soloIsOneRowAtATimeAndEndsWithItsLight() {
        undoManager.asOneEvent { state.addLight() }
        undoManager.asOneEvent { state.addLight() }
        state.toggleSolo(.sky)
        state.toggleSolo(.light(.extra(1)))
        #expect(state.soloedSource == .light(.extra(1)))
        #expect(state.soloName == "Local 2")
        undoManager.asOneEvent { state.removeLight(at: 0) }
        #expect(state.soloedSource == nil && state.pictureScene == state.shownScene)
        // Gone by undo instead: the Solo ends for good, and doesn't come back by itself on
        // the next light to take that place.
        state.toggleSolo(.light(.extra(0)))
        undoManager.undo()
        undoManager.undo()
        undoManager.undo()
        #expect(state.scene.lighting.lights.isEmpty)
        #expect(state.soloedSource == nil && state.pictureScene == state.shownScene)
        undoManager.asOneEvent { state.addLight() }
        #expect(state.viewport.soloedSource == nil && state.pictureScene == state.shownScene)
        // The sun's place never moves: its Solo stays through a change to the extra lights.
        state.toggleSolo(.light(.sun))
        undoManager.asOneEvent { state.addLight() }
        #expect(state.soloedSource == .light(.sun))
    }

    /// A Solo belongs to the scene it was switched on in: another scene or a preset ends it,
    /// whichever row it is on, and a mood, which replaces the extra lights, ends one on those.
    @Test func soloEndsWithAnotherSceneOrAMoodsLights() {
        state.toggleSolo(.sky)
        state.load(SceneModel(), from: nil, actionName: "Load Preset")
        #expect(state.viewport.soloedSource == nil)

        undoManager.asOneEvent { state.addLight() }
        state.toggleSolo(.light(.extra(0)))
        undoManager.asOneEvent { state.applyLightingMood(LightingMood.all[0]) }
        #expect(state.viewport.soloedSource == nil)
        state.toggleSolo(.emissive)
        undoManager.asOneEvent { state.applyLightingMood(LightingMood.all[1]) }
        #expect(state.soloedSource == .emissive, "a mood leaves a Solo that isn't on an extra light")
    }

    /// Halve and double are one stop each and one undo step, and stop where the number box
    /// does; at 0 there is nothing to double.
    @Test func halveAndDoubleMoveOneStop() {
        let sun = state.scene.lighting.sunBrightness
        undoManager.asOneEvent { state.scaleBrightness(of: .light(.sun), by: 0.5) }
        #expect(state.scene.lighting.sunBrightness == sun / 2)
        #expect(undoManager.undoActionName == "Halve Sun Brightness")
        undoManager.asOneEvent { state.scaleBrightness(of: .sky, by: 2) }
        #expect(state.scene.lighting.skyBrightness == Lighting().skyBrightness * 2)
        #expect(undoManager.undoActionName == "Double Sky Brightness")
        undoManager.asOneEvent { state.scaleBrightness(of: .emissive, by: 2) }
        #expect(state.scene.lighting.emissiveMultiplier == 2)

        var lighting = Lighting()
        lighting.sunBrightness = Lighting.sunBrightnessRange.upperBound * 0.75
        lighting.scaleBrightness(of: .light(.sun), by: 2)
        #expect(lighting.sunBrightness == Lighting.sunBrightnessRange.upperBound)
        lighting.skyBrightness = 0
        lighting.scaleBrightness(of: .sky, by: 2)
        #expect(lighting.skyBrightness == 0)
    }

    @Test(arguments: [(1.0, "0 stops"), (2.0, "+1.0 stops"), (0.5, "−1.0 stops"), (0.33, "−1.6 stops"),
                      (8.0, "+3.0 stops"), (0.98, "0 stops"), (0.0, "no light")])
    func brightnessReadsInStops(brightness: Double, text: String) {
        #expect(Stops.text(brightness) == text)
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
