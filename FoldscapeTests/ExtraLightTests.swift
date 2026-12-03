import Foundation
import Metal
import Testing
@testable import Foldscape

/// Step 23a: extra lights beside the sun (directional and headlight), saved, clamped, blended,
/// undone, and drawn.
@MainActor
struct ExtraLightTests {
    // MARK: Model and files

    @Test func lightsAreSavedAndOlderFilesHaveNone() throws {
        var scene = SceneModel()
        scene.lighting.lights = [Light.fill(for: scene.lighting), .headlight]
        #expect(try SceneFile.scene(from: SceneFile.data(for: scene)) == scene)
        let older = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "sunAzimuth": 30 } } }"#
        #expect(try SceneFile.scene(from: Data(older.utf8)).lighting.lights.isEmpty)
    }

    @Test func loadingKeepsAtMostThreeLightsInRange() throws {
        let light = #"{ "kind": "directional", "brightness": 99, "elevation": 200, "colour": [2, -1, 0.5] }"#
        let lights = Array(repeating: light, count: 5).joined(separator: ",")
        let file = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "lights": [\#(lights)] } } }"#
        let loaded = try SceneFile.scene(from: Data(file.utf8)).lighting.lights
        #expect(loaded.count == Lighting.maxExtraLights)
        #expect(loaded[0].brightness == Light.brightnessRange.upperBound)
        #expect(loaded[0].elevation == 90)
        #expect(loaded[0].colour == [1, 0, 0.5])
    }

    /// A light with only some fields (or an unknown kind) keeps the defaults for the rest.
    @Test func missingLightFieldsKeepTheirDefaults() throws {
        let file = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "lights": [{ "kind": "laser", "brightness": 2 }] } } }"#
        let light = try #require(try SceneFile.scene(from: Data(file.utf8)).lighting.lights.first)
        var expected = Light()
        expected.brightness = 2
        #expect(light == expected)
    }

    @Test func fillLightFacesAwayFromTheSun() {
        let lighting = Lighting()
        let fill = Light.fill(for: lighting)
        let yaw = SceneModel().camera.yaw
        let sun = lighting.sunDirection(cameraYaw: yaw), light = fill.direction(cameraYaw: yaw)
        // Opposite sides, seen from above.
        #expect(sun.x * light.x + sun.z * light.z < 0)
        #expect(abs(fill.brightness - lighting.sunBrightness / 3) < 1e-12)
        var sunOff = lighting
        sunOff.sunBrightness = 0
        #expect(Light.fill(for: sunOff).brightness > 0, "a fill light with the sun off still shows")
    }

    // MARK: Blending

    private static let yaws = (a: 0.0, b: 0.0, mix: 0.0)

    @Test func aLightOnOneEndFadesIn() {
        let a = Lighting()
        var b = a
        b.lights = [.headlight]
        let quarter = Lighting.blend(a, b, 0.25, cameraYaws: Self.yaws)
        #expect(quarter.lights.count == 1)
        #expect(abs(quarter.lights[0].brightness - Light.headlight.brightness / 4) < 1e-12)
        let back = Lighting.blend(b, a, 0.25, cameraYaws: Self.yaws)
        #expect(abs(back.lights[0].brightness - Light.headlight.brightness * 3 / 4) < 1e-12)
    }

    /// Two kinds in one place: the first dims to nothing at the halfway point, then the second
    /// rises from nothing. No light pops.
    @Test func differentKindsSwapAtHalfwayInTheDark() {
        var a = Lighting(), b = Lighting()
        a.lights = [Light.fill(for: a)]
        b.lights = [.headlight]
        let early = Lighting.blend(a, b, 0.25, cameraYaws: Self.yaws).lights[0]
        let middle = Lighting.blend(a, b, 0.5, cameraYaws: Self.yaws).lights[0]
        let late = Lighting.blend(a, b, 0.75, cameraYaws: Self.yaws).lights[0]
        #expect(early.kind == .directional && abs(early.brightness - a.lights[0].brightness / 2) < 1e-12)
        #expect(middle.brightness == 0)
        #expect(late.kind == .headlight && abs(late.brightness - Light.headlight.brightness / 2) < 1e-12)
    }

    @Test func sameKindsBlendSettingBySetting() {
        var a = Lighting(), b = Lighting()
        a.lights = [Light(azimuth: 170, brightness: 1)]
        b.lights = [Light(azimuth: -170, brightness: 3)]
        let middle = Lighting.blend(a, b, 0.5, cameraYaws: Self.yaws).lights[0]
        #expect(abs(abs(middle.azimuth) - 180) < 1e-9)  // the short way round
        #expect(abs(middle.brightness - 2) < 1e-12)
    }

    /// The mixer leaves the lights alone at A and gives B's at 1, like everything else.
    @Test func mixerEndsAreExact() {
        var a = SceneModel(), b = SceneModel()
        b.lighting.lights = [.headlight, Light.fill(for: b.lighting)]
        var mixer = Mixer()
        mixer.b = Mixer.Channel(name: "B", from: b)
        mixer.amount = 0
        #expect(mixer.applied(to: a).lighting.lights.isEmpty)
        mixer.amount = 1
        #expect(mixer.applied(to: a).lighting.lights == b.lighting.lights)
        a.lighting.lights = [.headlight]
        mixer.amount = 0.5
        #expect(mixer.applied(to: a).lighting.lights.count == 2)
    }

    // MARK: Undo

    @Test func addingAndRemovingAreOneUndoStepEach() {
        let state = AppState(presetLibrary: .noPresets)
        let undoManager = UndoManager.groupedByHand()
        state.undoManager = undoManager

        undoManager.asOneEvent { state.addLight() }
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights.map(\.kind) == [.directional, .headlight])
        #expect(state.shownLight == .extra(1))
        undoManager.asOneEvent { state.removeLight(at: 0) }
        #expect(state.scene.lighting.lights.map(\.kind) == [.headlight])
        undoManager.undo()
        #expect(state.scene.lighting.lights.map(\.kind) == [.directional, .headlight])
        undoManager.undo()
        #expect(state.scene.lighting.lights.count == 1)
        undoManager.undo()
        #expect(state.scene.lighting.lights.isEmpty)
        #expect(state.shownLight == .sun)

        for _ in 0..<5 { undoManager.asOneEvent { state.addLight() } }
        #expect(state.scene.lighting.lights.count == Lighting.maxExtraLights)
        #expect(state.canAddLight == false)
    }

    // MARK: Drawing

    static let renderer = Renderer()
    static let width = 80, height = 60

    /// The reference shape's bare box, half-side 1, seen square on from 5 away.
    static func boxScene() -> SceneModel {
        var box = Fractal.reference
        box.iterations = 0
        let grey = SIMD3<Double>(repeating: 0.5)
        return SceneModel(
            camera: OrbitCamera(target: [0, 0, 0], distance: 5, yaw: 0, pitch: 0, fieldOfView: 30),
            fractal: box,
            lighting: Lighting(sunBrightness: 0, skyBrightness: 0, bounces: 1),
            material: Material(dark: grey, light: grey, top: grey,
                               planeColours: Array(repeating: grey, count: Material.planeColourCount),
                               slopeAmount: 0, gradientAmount: 0))
    }

    /// Mean of red, green and blue per pixel, linear, before tone mapping.
    static func averages(_ scene: SceneModel, samples: Int) -> [Float] {
        let texture = renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                  scene: scene, debugView: .shaded)
        return texture.averageBrightness(samples: samples)
    }

    /// An extra directional light lights exactly as the sun does: the sun alone, and the sun off
    /// with the same light as an extra, give the same picture (the sun behind the camera, so no
    /// camera ray sees its glow; the random numbers are drawn in the same order).
    @Test func directionalLightMatchesTheSun() {
        var sunLit = Self.boxScene()
        sunLit.camera.pitch = 20
        sunLit.lighting.sunBrightness = 2
        sunLit.lighting.sunFollowsCamera = true
        sunLit.lighting.sunAzimuth = 30  // behind the camera, a little to the right
        sunLit.lighting.sunElevation = 40
        sunLit.lighting.bounces = 3
        var extraLit = sunLit
        extraLit.lighting.lights = [sunLit.lighting.sun]
        extraLit.lighting.sunBrightness = 0

        let a = Self.averages(sunLit, samples: 8), b = Self.averages(extraLit, samples: 8)
        let worst = zip(a, b).map { abs($0 - $1) }.max() ?? 0
        #expect(a.contains { $0 > 0.3 }, "the sun lit nothing")
        #expect(worst < 1e-4, "differ by up to \(worst)")
    }

    /// A headlight as a real lamp (fall-off 1), all round: the only kind before step 29.
    static let realLamp = Light(kind: .headlight, brightness: 0.5, falloff: 1)
    static let centre = (height / 2) * width + width / 2

    /// How far away the box's face is in the middle of the picture (the surface probe measures it).
    static func distanceToTheFace(_ scene: SceneModel) -> Double {
        let probe = renderer.renderAccumulation(width: width, height: height, samples: 1,
                                                scene: scene, debugView: .focusProbe)
        return Double(probe.rgbaFloats()[4 * centre])
    }

    /// Step 23a's "done when": a headlight alone (no sun, no sky) lights the face it looks at,
    /// as bright as its setting at the orbit distance times the inverse square: 0.5 grey ×
    /// brightness × (5 / d)² in the middle of the picture, d being how far away the face is.
    @Test func headlightLightsWhatTheCameraSeesWithInverseSquareFalloff() {
        var scene = Self.boxScene()
        scene.lighting.lights = [Self.realLamp]
        let values = Self.averages(scene, samples: 4)
        let middle = values[Self.centre]
        let d = Self.distanceToTheFace(scene)
        #expect(d > 1 && d < 5, "the face is \(d) away")
        let expected = Float(0.5 * Self.realLamp.brightness * 25 / (d * d))
        #expect(abs(middle - expected) / expected < 0.01, "middle \(middle), expected \(expected)")
        #expect(values[0] == 0, "the sky is black without a sky")

        scene.lighting.lights = []
        #expect(Self.averages(scene, samples: 1).allSatisfy { $0 == 0 }, "no light, no picture")
    }

    /// Two differently coloured lights show at once: one red from the left, one blue from the
    /// right, both reaching the middle of the box's front face (and nothing green anywhere).
    @Test func twoColouredLightsShowAtOnce() {
        var scene = Self.boxScene()
        scene.lighting.lights = [
            Light(kind: .directional, azimuth: -60, elevation: 0, size: 0, brightness: 2, colour: [1, 0, 0]),
            Light(kind: .directional, azimuth: 60, elevation: 0, size: 0, brightness: 2, colour: [0, 0, 1]),
        ]
        let texture = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 2,
                                                       scene: scene, debugView: .shaded)
        let sums = texture.rgbaFloats()
        let middle = 4 * ((Self.height / 2) * Self.width + Self.width / 2)
        // The front face faces the camera: both lights reach it at 30° from its normal.
        #expect(sums[middle] > 0.1 && sums[middle + 2] > 0.1, "red \(sums[middle]), blue \(sums[middle + 2])")
        #expect(sums[middle + 1] == 0, "no green light anywhere")
    }

    // MARK: The headlight's beam, fall-off and switch (step 29)

    /// A headlight saved before step 29 has no beam or fall-off: it stays an all-round real lamp.
    @Test func olderHeadlightsStayAllRoundRealLamps() throws {
        let file = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "lights": [{ "kind": "headlight", "brightness": 0.5 }] } } }"#
        let light = try #require(try SceneFile.scene(from: Data(file.utf8)).lighting.lights.first)
        #expect(light.beamWidth == Light.allRoundBeam && light.falloff == 1)
        #expect(light == Light(kind: .headlight, brightness: 0.5))
    }

    @Test func beamAndFalloffAreClamped() {
        let wild = Light(kind: .headlight, beamWidth: 900, beamEdge: -2, falloff: 7).clamped()
        #expect(wild.beamWidth == 360 && wild.beamEdge == 0 && wild.falloff == 1)
        let narrow = Light(kind: .headlight, beamWidth: 0, beamEdge: 3, falloff: -1).clamped()
        #expect(narrow.beamWidth == Light.beamWidthRange.lowerBound && narrow.beamEdge == 1 && narrow.falloff == 0)
    }

    @Test func beamAndFalloffBlend() {
        var a = Lighting(), b = Lighting()
        a.lights = [Light(kind: .headlight, beamWidth: 40, beamEdge: 0, falloff: 0)]
        b.lights = [Light(kind: .headlight, beamWidth: 120, beamEdge: 1, falloff: 1)]
        let quarter = Lighting.blend(a, b, 0.25, cameraYaws: Self.yaws).lights[0]
        #expect(abs(quarter.beamWidth - 60) < 1e-12 && abs(quarter.beamEdge - 0.25) < 1e-12)
        #expect(abs(quarter.falloff - 0.25) < 1e-12)
    }

    /// Nothing the camera can see dims as a soft-edged beam closes from all round: just under
    /// 360 the fade is still behind the camera (a blend through 360 once jumped by 6 %).
    @Test func aBeamJustUnderAllRoundStillLightsEverythingInView() {
        let camera = SceneModel().camera
        let allRound = ExtraLightUniforms(Light(kind: .headlight, beamEdge: 1), camera: camera)
        #expect(allRound.beamCosOuter < -1 && allRound.beamCosInner < -1, "no beam at all")
        let nearly = ExtraLightUniforms(Light(kind: .headlight, beamWidth: 359, beamEdge: 1), camera: camera)
        // The widest lens sees 60° off its middle, and its corners a little more.
        #expect(nearly.beamCosInner < Float(cos(170 * Double.pi / 180)), "the fade starts behind the camera")
        let half = ExtraLightUniforms(Light(kind: .headlight, beamWidth: 180, beamEdge: 1), camera: camera)
        #expect(abs(half.beamCosInner - 1) < 1e-6 && abs(half.beamCosOuter) < 1e-6, "up to 180 the edge is the setting's")
    }

    /// The angle between the camera's view and the ray through the middle of a pixel, in degrees.
    static func angleOffAxis(column: Int, row: Int) -> Double {
        let perPixel = tan(15 * Double.pi / 180) / Double(height / 2)   // the box scene's lens is 30° tall
        let x = (Double(column) + 0.5 - Double(width) / 2) * perPixel
        let y = (Double(row) + 0.5 - Double(height) / 2) * perPixel
        return atan((x * x + y * y).squareRoot()) * 180 / .pi
    }

    /// The beam against the same lamp all round, pixel by pixel on the box's face: full inside
    /// the inner cone, nothing outside the outer one, and the eased share between
    /// (t²(3 − 2t), t running from the outer cone's cosine to the inner one's).
    @Test(arguments: [(16.0, 0.0), (40.0, 1.0), (30.0, 0.5)])
    func theBeamLightsItsConeAndFadesAtTheEdge(width: Double, edge: Double) {
        var scene = Self.boxScene()
        scene.lighting.lights = [Self.realLamp]
        let allRound = Self.averages(scene, samples: 16)
        scene.lighting.lights[0].beamWidth = width
        scene.lighting.lights[0].beamEdge = edge
        let beam = Self.averages(scene, samples: 16)

        let cosOuter = cos(width / 2 * .pi / 180), cosInner = cos(width / 2 * (1 - edge) * .pi / 180)
        var inside = 0, outside = 0, between = 0
        // Up the middle column and along the middle row: every pixel there is on the face.
        let pixels = (4..<Self.height - 4).map { (Self.width / 2, $0) } + (14..<Self.width - 14).map { ($0, Self.height / 2) }
        for (column, row) in pixels {
            let index = row * Self.width + column
            #expect(allRound[index] > 0.05, "pixel \(column), \(row) is on the lit face")
            let angle = Self.angleOffAxis(column: column, row: row)
            let t = max(0, min(1, (cos(angle * .pi / 180) - cosOuter) / max(cosInner - cosOuter, 1e-9)))
            let expected = t * t * (3 - 2 * t)
            let share = Double(beam[index] / allRound[index])
            // A pixel is half a degree wide, so one that straddles a hard edge is part lit.
            if abs(angle - width / 2) < 0.6 && edge == 0 { continue }
            #expect(abs(share - expected) < 0.04, "\(angle)° off the beam's middle: \(share), expected \(expected)")
            if expected == 1 { inside += 1 } else if expected == 0 { outside += 1 } else { between += 1 }
        }
        // With soft edge 1 the fade starts in the very middle: no pixel is in full light.
        #expect(edge == 1 || inside > 0, "some of the face is in full light")
        #expect(edge == 0 ? outside > 0 : between > 3, "the edge of the beam is on the face")
    }

    /// Fall-off 0 lights near and far alike: the face gets the brightness itself, however far
    /// away it is; halfway, the inverse square's square root.
    @Test func falloffSetsHowFastTheLightFades() {
        var scene = Self.boxScene()
        let d = Self.distanceToTheFace(scene)
        for (falloff, nearness) in [(0.0, 1.0), (0.5, 5 / d), (1.0, 25 / (d * d))] {
            scene.lighting.lights = [Light(kind: .headlight, brightness: 0.4, falloff: falloff)]
            let middle = Self.averages(scene, samples: 4)[Self.centre]
            let expected = Float(0.5 * 0.4 * nearness)
            #expect(abs(middle - expected) / expected < 0.01, "fall-off \(falloff): \(middle), expected \(expected)")
        }
    }

    @Test func theSwitchKeepsTheHeadlightsSettingsAndIsOneUndoStepEachWay() {
        let state = AppState(presetLibrary: .noPresets)
        let undoManager = UndoManager.groupedByHand()
        state.undoManager = undoManager

        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights == [.headlight] && state.hasHeadlight)
        #expect(state.shownLight == .extra(0))
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights.count == 1, "on twice is still one headlight")

        var narrowed = Light.headlight
        narrowed.beamWidth = 50
        narrowed.brightness = 0.1
        undoManager.asOneEvent { state.set(\.lighting.lights, to: [narrowed], actionName: "Change Light Beam width") }
        undoManager.asOneEvent { state.switchHeadlight(on: false) }
        #expect(state.scene.lighting.lights.isEmpty && !state.hasHeadlight)
        #expect(state.shownLight == .sun)
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights == [narrowed], "it comes back as it was")

        undoManager.undo()
        #expect(state.scene.lighting.lights.isEmpty)
        undoManager.undo()
        #expect(state.scene.lighting.lights == [narrowed])

        // Another scene starts from a new headlight, not the last scene's.
        undoManager.asOneEvent { state.switchHeadlight(on: false) }
        undoManager.asOneEvent { state.load(SceneModel(), from: nil, actionName: "Choose Preset") }
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights == [.headlight])
    }

    /// The headlight is one of the three extra lights: with three others there is no room to
    /// switch it on, but one that is on can always be switched off, and off takes the headlight
    /// (the shown one first), never another light.
    @Test func theSwitchSharesTheThreePlaces() {
        let state = AppState(presetLibrary: .noPresets)
        let undoManager = UndoManager.groupedByHand()
        state.undoManager = undoManager

        for _ in 0..<3 { undoManager.asOneEvent { state.addLight() } }
        #expect(!state.canSwitchHeadlight)
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(!state.hasHeadlight && state.scene.lighting.lights.count == 3)

        undoManager.asOneEvent { state.removeLight(at: 1) }
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights.map(\.kind) == [.directional, .directional, .headlight])
        #expect(state.canSwitchHeadlight && !state.canAddLight)
        state.selectedLight = .extra(0)
        undoManager.asOneEvent { state.switchHeadlight(on: false) }
        #expect(state.scene.lighting.lights.map(\.kind) == [.directional, .directional])
        #expect(state.shownLight == .extra(0), "the shown light stays shown when the headlight goes")
        undoManager.undo()
        state.selectedLight = .sun
        undoManager.asOneEvent { state.switchHeadlight(on: false) }
        #expect(state.shownLight == .sun, "so does the sun")

        // A headlight before the shown light: the shown light moves up a place with it.
        undoManager.asOneEvent { state.set(\.lighting.lights, to: [.headlight, Light(azimuth: 10), Light(azimuth: 20)],
                                           actionName: "Open") }
        state.selectedLight = .extra(2)
        undoManager.asOneEvent { state.switchHeadlight(on: false) }
        #expect(state.shownLight == .extra(1) && state.scene.lighting.light(state.shownLight)?.azimuth == 20)

        // An older file may hold two headlights: off takes the shown one.
        var first = Light.headlight, second = Light.headlight
        first.brightness = 1
        second.brightness = 2
        undoManager.asOneEvent { state.set(\.lighting.lights, to: [first, second], actionName: "Open") }
        state.selectedLight = .extra(0)
        undoManager.asOneEvent { state.switchHeadlight(on: false) }
        #expect(state.scene.lighting.lights == [second])
    }
}
