import Foundation
import Metal
import Testing
@testable import Foldscape

/// Step 23a: extra lights beside the sun (directional and headlight), saved, clamped, blended,
/// undone, and drawn.
nonisolated struct ExtraLightTests {
    // MARK: Model and files

    @Test(.tags(.model)) func lightsAreSavedAndOlderFilesHaveNone() throws {
        var scene = SceneModel()
        scene.lighting.lights = [Light.fill(for: scene.lighting), .headlight]
        #expect(try SceneFile.scene(from: SceneFile.data(for: scene)) == scene)
        let older = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "sunAzimuth": 30 } } }"#
        #expect(try SceneFile.scene(from: Data(older.utf8)).lighting.lights.isEmpty)
    }

    @Test(.tags(.model)) func loadingKeepsAtMostThreeLightsInRange() throws {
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
    @Test(.tags(.model)) func missingLightFieldsKeepTheirDefaults() throws {
        let file = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "lights": [{ "kind": "laser", "brightness": 2 }] } } }"#
        let light = try #require(try SceneFile.scene(from: Data(file.utf8)).lighting.lights.first)
        var expected = Light()
        expected.brightness = 2
        #expect(light == expected)
    }

    @Test(.tags(.model)) func fillLightFacesAwayFromTheSun() {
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

    @Test(.tags(.model)) func aLightOnOneEndFadesIn() {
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
    @Test(.tags(.model)) func differentKindsSwapAtHalfwayInTheDark() {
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

    @Test(.tags(.model)) func sameKindsBlendSettingBySetting() {
        var a = Lighting(), b = Lighting()
        a.lights = [Light(azimuth: 170, brightness: 1)]
        b.lights = [Light(azimuth: -170, brightness: 3)]
        let middle = Lighting.blend(a, b, 0.5, cameraYaws: Self.yaws).lights[0]
        #expect(abs(abs(middle.azimuth) - 180) < 1e-9)  // the short way round
        #expect(abs(middle.brightness - 2) < 1e-12)
    }

    /// The mixer leaves the lights alone at A and gives B's at 1, like everything else.
    @Test(.tags(.model)) func mixerEndsAreExact() {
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

    /// With "only animated" on, the Lights section shows only the picked light's rows: when the
    /// picked light doesn't change in the clip but another does, that one is shown instead, so
    /// the section isn't left as a heading and an empty picker.
    @Test(.tags(.model)) func filteringShowsALightThatChanges() {
        var document = SceneDocument()
        var lit = SceneModel()
        lit.lighting.lights = [Light.fill(for: lit.lighting), Light.fill(for: lit.lighting)]
        document.addKey(lit, at: 0)
        lit.lighting.lights[1].brightness = 0.1
        document.addKey(lit, at: 2)
        let animated = document.timeline.animatedPaths()
        let lighting = lit.lighting
        #expect(lighting.animatedLight(insteadOf: .sun, animated: animated) == .extra(1))
        #expect(lighting.animatedLight(insteadOf: .extra(0), animated: animated) == .extra(1))
        #expect(lighting.animatedLight(insteadOf: .extra(1), animated: animated) == nil)  // already shown
        #expect(lighting.animatedLight(insteadOf: .sun, animated: ["camera.distance"]) == nil)  // no light changes
        #expect(lighting.animatedLight(insteadOf: .extra(0), animated: ["sunColour"]) == .sun)
    }

    /// A light that only some keys have (added between two keys) changes in the clip, so with
    /// "only animated" on its rows show, not just the Lights heading.
    @Test(.tags(.model)) func aLightAddedBetweenKeysIsAnimated() {
        var document = SceneDocument()
        var lit = SceneModel()
        lit.lighting.lights = [Light.fill(for: lit.lighting)]
        document.addKey(lit, at: 0)
        lit.lighting.lights.append(.headlight)
        document.addKey(lit, at: 2)
        let animated = document.timeline.animatedPaths()
        #expect(SettingMarks.covers(animated, "lights[1].brightness"))
        #expect(SettingMarks.covers(animated, "lights[1].kind"))
        #expect(SettingMarks.covers(animated, "lights[0]") == false)
        #expect(lit.lighting.animatedLight(insteadOf: .sun, animated: animated) == .extra(1))
    }

    // MARK: Undo

    @Test(.tags(.model)) @MainActor func addingAndRemovingAreOneUndoStepEach() {
        let (state, undoManager) = AppState.forTestsWithUndo()

        undoManager.asOneEvent { state.addLight() }
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights.map(\.kind) == [.local, .headlight])
        #expect(state.shownLight == .extra(1))
        undoManager.asOneEvent { state.removeLight(at: 0) }
        #expect(state.scene.lighting.lights.map(\.kind) == [.headlight])
        undoManager.undo()
        #expect(state.scene.lighting.lights.map(\.kind) == [.local, .headlight])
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

    @MainActor static let renderer = ReferenceImageTests.renderer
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
            material: Material(top: grey,
                               slopeAmount: 0,
                               gradientColours: Array(repeating: grey, count: Material.gradientColourCount)))
    }

    /// Mean of red, green and blue per pixel, linear, before tone mapping.
    @MainActor static func averages(_ scene: SceneModel, samples: Int) -> [Float] {
        let texture = renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                  scene: scene, debugView: .shaded)
        return texture.averageBrightness(samples: samples)
    }

    /// An extra directional light lights exactly as the sun does: the sun alone, and the sun off
    /// with the same light as an extra, give the same picture (the sun behind the camera, so no
    /// camera ray sees its glow; the random numbers are drawn in the same order).
    @Test(.tags(.gpu)) @MainActor func directionalLightMatchesTheSun() {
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

    /// The same with each layer of the surface on. The surface's answer to one light is
    /// written twice in `PathTracer.h`: in `evaluateLight()`, and again in `radiance()`'s path
    /// for a scene whose only light is the sun, so a term added or corrected in one alone
    /// would change the sun's light the moment any extra light is added. Direct light only
    /// (Bounces 1): that is the part written twice.
    @Test(.tags(.gpu), arguments: [
        "gloss", "metal", "coat", "sheen", "translucency", "glass", "glass on a half-metal", "subsurface",
        "coat, sheen and subsurface",
    ])
    @MainActor func directionalLightMatchesTheSunOnEverySurfaceLayer(_ layer: String) {
        var sunLit = Self.boxScene()
        sunLit.camera.pitch = 20
        sunLit.lighting.sunBrightness = 2
        sunLit.lighting.sunFollowsCamera = true
        sunLit.lighting.sunAzimuth = 30
        sunLit.lighting.sunElevation = 40
        switch layer {
        case "gloss": sunLit.material.roughness = 0.3
        case "metal": (sunLit.material.roughness, sunLit.material.metal) = (0.3, 1)
        case "coat": sunLit.material.coat = 1
        case "sheen": sunLit.material.sheen = 1
        case "translucency": sunLit.material.translucency = 1
        case "glass": (sunLit.material.roughness, sunLit.material.transmission) = (0.3, 0.8)
        case "glass on a half-metal":
            (sunLit.material.roughness, sunLit.material.metal, sunLit.material.transmission) = (0.3, 0.5, 0.8)
        case "subsurface": sunLit.material.subsurface = 0.8
        default:
            (sunLit.material.roughness, sunLit.material.coat) = (0.4, 1)
            (sunLit.material.sheen, sunLit.material.subsurface) = (1, 0.5)
        }
        var extraLit = sunLit
        extraLit.lighting.lights = [sunLit.lighting.sun]
        extraLit.lighting.sunBrightness = 0

        var plainScene = sunLit
        plainScene.material = Self.boxScene().material
        let plain = Self.averages(plainScene, samples: 8)
        let a = Self.averages(sunLit, samples: 8), b = Self.averages(extraLit, samples: 8)
        let worst = zip(a, b).map { abs($0 - $1) }.max() ?? 0
        #expect(a.contains { $0 > 0.05 }, "the sun lit nothing")
        #expect(zip(a, plain).contains { abs($0 - $1) > 0.01 }, "the layer changed nothing, so nothing was compared")
        #expect(worst < 1e-4, "differ by up to \(worst)")
    }

    /// A headlight as a real lamp (fall-off 1), all round: the only kind before step 29.
    static let realLamp = Light(kind: .headlight, brightness: 0.5, falloff: 1)
    static let centre = (height / 2) * width + width / 2

    /// How far away the box's face is in the middle of the picture (the surface probe measures it).
    @MainActor static func distanceToTheFace(_ scene: SceneModel) -> Double {
        let probe = renderer.renderAccumulation(width: width, height: height, samples: 1,
                                                scene: scene, debugView: .focusProbe)
        return Double(probe.rgbaFloats()[4 * centre])
    }

    /// Step 23a's "done when": a headlight alone (no sun, no sky) lights the face it looks at,
    /// as bright as its setting at the orbit distance times the inverse square: 0.5 grey ×
    /// brightness × (5 / d)² in the middle of the picture, d being how far away the face is.
    @Test(.tags(.gpu)) @MainActor func headlightLightsWhatTheCameraSeesWithInverseSquareFalloff() {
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
    @Test(.tags(.gpu)) @MainActor func twoColouredLightsShowAtOnce() {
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
    @Test(.tags(.model)) func olderHeadlightsStayAllRoundRealLamps() throws {
        let file = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "lights": [{ "kind": "headlight", "brightness": 0.5 }] } } }"#
        let light = try #require(try SceneFile.scene(from: Data(file.utf8)).lighting.lights.first)
        #expect(light.beamWidth == Light.allRoundBeam && light.falloff == 1)
        #expect(light == Light(kind: .headlight, brightness: 0.5))
    }

    /// A typed azimuth goes through `clamped()` (the Light tab, step 35): it wraps round to
    /// the same direction instead of stopping at 180.
    @Test(.tags(.model)) func aTypedAzimuthWrapsRound() {
        #expect(Light(azimuth: 270).clamped().azimuth == -90)
        #expect(Light(azimuth: -200).clamped().azimuth == 160)
        for bad in [Double.nan, .infinity, -.infinity] {
            #expect(Light(azimuth: bad).clamped().azimuth == 0)
        }
    }

    @Test(.tags(.model)) func beamAndFalloffAreClamped() {
        let wild = Light(kind: .headlight, beamWidth: 900, beamEdge: -2, falloff: 7).clamped()
        #expect(wild.beamWidth == 360 && wild.beamEdge == 0 && wild.falloff == 1)
        let narrow = Light(kind: .headlight, beamWidth: 0, beamEdge: 3, falloff: -1).clamped()
        #expect(narrow.beamWidth == Light.beamWidthRange.lowerBound && narrow.beamEdge == 1 && narrow.falloff == 0)
    }

    /// The sun and a directional light may be 90° wide (step 71-3); a headlight's Size is its
    /// bulb and keeps 45°.
    @Test(.tags(.model)) func sizeIsClampedByTheKindOfLight() {
        #expect(Light(kind: .directional, size: 200).clamped().size == 90)
        #expect(Light(kind: .directional, size: 60).clamped().size == 60)
        #expect(Light(kind: .headlight, size: 60).clamped().size == Light.headlightSizeRange.upperBound)
        #expect(Light(kind: .headlight, size: -3).clamped().size == 0)
        var lighting = Lighting()
        lighting.sunSize = 200
        #expect(lighting.clamped().sunSize == Lighting.sunSizeRange.upperBound)
    }

    @Test(.tags(.model)) func beamAndFalloffBlend() {
        var a = Lighting(), b = Lighting()
        a.lights = [Light(kind: .headlight, beamWidth: 40, beamEdge: 0, falloff: 0)]
        b.lights = [Light(kind: .headlight, beamWidth: 120, beamEdge: 1, falloff: 1)]
        let quarter = Lighting.blend(a, b, 0.25, cameraYaws: Self.yaws).lights[0]
        #expect(abs(quarter.beamWidth - 60) < 1e-12 && abs(quarter.beamEdge - 0.25) < 1e-12)
        #expect(abs(quarter.falloff - 0.25) < 1e-12)
    }

    /// Nothing the camera can see dims as a soft-edged beam closes from all round: just under
    /// 360 the fade is still behind the camera (a blend through 360 once jumped by 6 %).
    @Test(.tags(.gpu)) func aBeamJustUnderAllRoundStillLightsEverythingInView() {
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

    @MainActor private static let allRound = RenderedOnce<SceneModel, [Float]>()

    /// The beam against the same lamp all round, pixel by pixel on the box's face: full inside
    /// the inner cone, nothing outside the outer one, and the eased share between
    /// (t²(3 − 2t), t running from the outer cone's cosine to the inner one's).
    @Test(.tags(.gpu), arguments: [(16.0, 0.0), (40.0, 1.0), (30.0, 0.5)])
    @MainActor func theBeamLightsItsConeAndFadesAtTheEdge(width: Double, edge: Double) {
        var scene = Self.boxScene()
        scene.lighting.lights = [Self.realLamp]
        // The same picture for all three beams.
        let allRound = Self.allRound.picture(for: scene) { Self.averages(scene, samples: 16) }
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
    @Test(.tags(.gpu)) @MainActor func falloffSetsHowFastTheLightFades() {
        var scene = Self.boxScene()
        let d = Self.distanceToTheFace(scene)
        for (falloff, nearness) in [(0.0, 1.0), (0.5, 5 / d), (1.0, 25 / (d * d))] {
            scene.lighting.lights = [Light(kind: .headlight, brightness: 0.4, falloff: falloff)]
            let middle = Self.averages(scene, samples: 4)[Self.centre]
            let expected = Float(0.5 * 0.4 * nearness)
            #expect(abs(middle - expected) / expected < 0.01, "fall-off \(falloff): \(middle), expected \(expected)")
        }
    }

    /// Off keeps the headlight in the scene with its settings (step 71b-1; until then off
    /// removed it and the settings were remembered only while the app ran).
    @Test(.tags(.model)) @MainActor func theSwitchKeepsTheHeadlightsSettingsAndIsOneUndoStepEachWay() {
        let (state, undoManager) = AppState.forTestsWithUndo()

        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights == [.headlight] && state.headlightIsOn)
        #expect(state.shownLight == .extra(0))
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights.count == 1, "on twice is still one headlight")

        var narrowed = Light.headlight
        narrowed.beamWidth = 50
        narrowed.brightness = 0.1
        undoManager.asOneEvent { state.set(\.lighting.lights, to: [narrowed], actionName: "Change Light Beam width") }
        undoManager.asOneEvent { state.switchHeadlight(on: false) }
        var off = narrowed
        off.isOn = false
        #expect(state.scene.lighting.lights == [off] && state.hasHeadlight && !state.headlightIsOn)
        #expect(undoManager.undoActionName == "Switch Headlight Off")
        #expect(state.shownLight == .extra(0), "it stays shown, so it can be set while off")
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights == [narrowed], "it comes back as it was")

        undoManager.undo()
        #expect(state.scene.lighting.lights == [off])
        undoManager.undo()
        #expect(state.scene.lighting.lights == [narrowed])

        // Removed to make room, it comes back as it was, switched on, until another scene is
        // loaded: that one starts from a new headlight.
        undoManager.asOneEvent { state.switchHeadlight(on: false) }
        undoManager.asOneEvent { state.removeLight(at: 0) }
        #expect(state.scene.lighting.lights.isEmpty && !state.hasHeadlight)
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights == [narrowed])
        undoManager.asOneEvent { state.removeLight(at: 0) }
        undoManager.asOneEvent { state.load(SceneModel(), from: nil, actionName: "Choose Preset") }
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights == [.headlight])
    }

    /// The headlight is one of the three extra lights: with three others there is no room for
    /// a first one, but one in the scene can always be switched, and its switch takes the
    /// headlight (the shown one first), never another light. Off, it keeps its place.
    @Test(.tags(.model)) @MainActor func theSwitchSharesTheThreePlaces() {
        let (state, undoManager) = AppState.forTestsWithUndo()

        for _ in 0..<3 { undoManager.asOneEvent { state.addLight() } }
        #expect(state.canSwitchHeadlight == false)
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.hasHeadlight == false)
        #expect(state.scene.lighting.lights.count == 3)

        undoManager.asOneEvent { state.removeLight(at: 1) }
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.scene.lighting.lights.map(\.kind) == [.local, .local, .headlight])
        #expect(state.canSwitchHeadlight && !state.canAddLight)
        state.viewport.selectedLight = .extra(0)
        undoManager.asOneEvent { state.switchHeadlight(on: false) }
        #expect(state.scene.lighting.lights.map(\.isOn) == [true, true, false], "only the headlight goes out")
        #expect(!state.canAddLight, "switched off it still holds its place")
        #expect(state.shownLight == .extra(0), "the shown light stays shown when the headlight goes out")
        undoManager.asOneEvent { state.switchHeadlight(on: true) }
        #expect(state.shownLight == .extra(2), "switched on, the headlight is shown")

        // An older file may hold two headlights: the switch takes the shown one.
        var first = Light.headlight, second = Light.headlight
        first.brightness = 1
        second.brightness = 2
        undoManager.asOneEvent { state.set(\.lighting.lights, to: [first, second], actionName: "Open") }
        state.viewport.selectedLight = .extra(0)
        undoManager.asOneEvent { state.switchHeadlight(on: false) }
        #expect(state.scene.lighting.lights.map(\.isOn) == [false, true])
        #expect(state.headlightIsOn, "the other one still shines")
    }

    /// Removing a light before the shown one moves the shown light up a place with it.
    @Test(.tags(.model)) @MainActor func removingALightBeforeTheShownOneKeepsItShown() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        undoManager.asOneEvent { state.set(\.lighting.lights, to: [.headlight, Light(azimuth: 10), Light(azimuth: 20)],
                                           actionName: "Open") }
        state.viewport.selectedLight = .extra(2)
        undoManager.asOneEvent { state.removeLight(at: 0) }
        #expect(state.shownLight == .extra(1) && state.scene.lighting.light(state.shownLight)?.azimuth == 20)
    }

    // MARK: Each light's switch (step 71b-1)

    @Test(.tags(.model)) @MainActor func aLightSwitchedOffKeepsItsSettingsAndIsSaved() throws {
        let (state, undoManager) = AppState.forTestsWithUndo()
        undoManager.asOneEvent { state.addLight() }
        let lit = state.scene.lighting

        undoManager.asOneEvent { state.switchLight(.sun, on: false) }
        #expect(undoManager.undoActionName == "Switch Sun Off")
        undoManager.asOneEvent { state.switchLight(.extra(0), on: false) }
        #expect(undoManager.undoActionName == "Switch Light 1 Off")
        var off = lit
        off.sunIsOn = false
        off.lights[0].isOn = false
        #expect(state.scene.lighting == off, "nothing but the switches changed")

        let saved = try SceneFile.scene(from: SceneFile.data(for: state.scene))
        #expect(saved.lighting == off)
        undoManager.undo()
        undoManager.undo()
        #expect(state.scene.lighting == lit)

        // A file from before the switch: every light is on, also a sun saved at brightness 0.
        let older = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "sunBrightness": 0, "lights": [{ "kind": "headlight" }] } } }"#
        let opened = try SceneFile.scene(from: Data(older.utf8)).lighting
        #expect(opened.sunIsOn && opened.lights[0].isOn && opened.sunBrightness == 0)
    }

    /// Off is sent as no light at all: the sun's light (which its halo multiplies) and an extra
    /// light's are zero, which the shader skips, so the picture is the one without that light.
    @Test(.tags(.model)) func aLightSwitchedOffIsSentAsNoLight() {
        var scene = SceneModel()
        scene.lighting.lights = [Light.bulb(for: scene.lighting, reach: 4), .headlight]
        scene.lighting.sunIsOn = false
        scene.lighting.lights[0].isOn = false
        let sent = LightingUniforms(scene)
        #expect(sent.sunLight == .zero)
        #expect(sent.lights.0.light == .zero)
        #expect(sent.lights.1.light != .zero, "the headlight is still on")

        var dark = scene
        dark.lighting.sunBrightness = 0
        dark.lighting.lights[0].brightness = 0
        dark.lighting.sunIsOn = true
        dark.lighting.lights[0].isOn = true
        #expect(SettingReachesGPUTests.sent(for: scene).fields == SettingReachesGPUTests.sent(for: dark).fields,
                "off is the same to the renderer as brightness 0")
    }

    /// The Sky and Emissive rows' switches (step 71b-2b): off keeps the brightness, is undone
    /// and saved, and is the same to the renderer as brightness 0, so no kernel knows of it.
    /// A file from before the switches opens with both on.
    @Test(.tags(.model)) @MainActor func theSkyAndTheGlowSwitchedOffKeepTheirBrightnessAndAreSentAsNone() throws {
        let (state, undoManager) = AppState.forTestsWithUndo()
        state.scene.material.emissionDriver.source = .orbit
        let lit = state.scene

        undoManager.asOneEvent { state.switchSky(on: false) }
        #expect(undoManager.undoActionName == "Switch Sky Off")
        undoManager.asOneEvent { state.switchEmissive(on: false) }
        #expect(undoManager.undoActionName == "Switch Emissive Off")
        var off = lit
        off.lighting.skyIsOn = false
        off.lighting.emissiveIsOn = false
        #expect(state.scene == off, "nothing but the switches changed")
        #expect(try SceneFile.scene(from: SceneFile.data(for: off)).lighting == off.lighting)

        var dark = lit
        dark.lighting.skyBrightness = 0
        dark.lighting.emissiveMultiplier = 0
        let sent = SettingReachesGPUTests.sent(for: off).fields
        #expect(sent == SettingReachesGPUTests.sent(for: dark).fields, "off is the same to the renderer as brightness 0")
        #expect(sent != SettingReachesGPUTests.sent(for: lit).fields)

        undoManager.undo()
        undoManager.undo()
        #expect(state.scene == lit)

        let older = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "skyBrightness": 0, "emissiveMultiplier": 0 } } }"#
        let opened = try SceneFile.scene(from: Data(older.utf8)).lighting
        #expect(opened.skyIsOn && opened.emissiveIsOn && opened.skyBrightness == 0 && opened.emissiveMultiplier == 0)
    }

    /// A light on at one end only fades by its brightness where the lit end has it, and Keep
    /// Mix halfway stores a light that is on at half its brightness.
    @Test(.tags(.model)) func aLightOnAtOneEndOnlyFadesWithoutAPop() {
        let yaws = (a: 0.0, b: 0.0, mix: 0.0)
        var a = Lighting(), b = Lighting()
        a.sunIsOn = false
        a.sunAzimuth = 100
        a.sunBrightness = 5
        b.sunAzimuth = -40
        b.sunBrightness = 2
        var bulb = Light(kind: .local, azimuth: 30, brightness: 3)
        a.lights = [bulb]
        bulb.isOn = false
        bulb.azimuth = -90
        b.lights = [bulb]

        let half = Lighting.blend(a, b, 0.5, cameraYaws: yaws)
        #expect(half.sunIsOn && half.sunBrightness == 1 && half.sunAzimuth == -40, "the lit end's sun, half as bright")
        #expect(half.lights[0].isOn && half.lights[0].brightness == 1.5 && half.lights[0].azimuth == 30)
        let nearlyA = Lighting.blend(a, b, 0.001, cameraYaws: yaws)
        #expect(nearlyA.sun.effectiveBrightness < 0.01, "the sun comes in from nothing")
        #expect(abs(nearlyA.lights[0].effectiveBrightness - 3) < 0.01)
        #expect(Lighting.blend(a, b, 0, cameraYaws: yaws) == a && Lighting.blend(a, b, 1, cameraYaws: yaws) == b,
                "the ends keep their stored brightness")

        // Off at both ends, the stored settings blend, so Keep Mix and Swap lose nothing.
        b.sunIsOn = false
        let dark = Lighting.blend(a, b, 0.5, cameraYaws: yaws)
        #expect(!dark.sunIsOn && dark.sunBrightness == 3.5)
    }

    /// The sky and the glow follow the lights' rule (step 71b-2b): on at one end only, each
    /// fades by its brightness with the lit end's colours; the sky as a backdrop fades with it.
    @Test(.tags(.model)) func theSkyAndTheGlowOnAtOneEndOnlyFadeWithoutAPop() {
        let yaws = (a: 0.0, b: 0.0, mix: 0.0)
        var a = Lighting(), b = Lighting()
        a.skyIsOn = false
        a.skyBrightness = 4
        a.skyZenith = [1, 0, 0]
        b.skyBrightness = 2
        b.skyZenith = [0, 0, 1]
        a.emissiveMultiplier = 6
        b.emissiveIsOn = false
        b.emissiveMultiplier = 2

        let half = Lighting.blend(a, b, 0.5, cameraYaws: yaws)
        #expect(half.skyIsOn && half.skyBrightness == 1 && half.skyZenith == b.skyZenith, "the lit end's sky, half as bright")
        #expect(half.emissiveIsOn && half.emissiveMultiplier == 3)
        let nearlyA = Lighting.blend(a, b, 0.001, cameraYaws: yaws)
        #expect(nearlyA.effectiveSkyBrightness < 0.01, "the sky comes in from nothing")
        #expect(abs(nearlyA.effectiveEmissiveMultiplier - 6) < 0.01)
        let nearlyB = Lighting.blend(a, b, 0.999, cameraYaws: yaws)
        #expect(abs(nearlyB.effectiveSkyBrightness - 2) < 0.01 && nearlyB.effectiveEmissiveMultiplier < 0.01)
        #expect(Lighting.blend(a, b, 0, cameraYaws: yaws) == a && Lighting.blend(a, b, 1, cameraYaws: yaws) == b,
                "the ends keep their stored brightness")

        // Into a separate backdrop, the sky that is off counts as the black it shows.
        b.separateBackground = true
        b.backgroundBrightness = 3
        #expect(Lighting.blend(a, b, 0.5, cameraYaws: yaws).backgroundBrightness == 1.5)

        // Off at both ends, the stored settings blend, so Keep Mix and Swap lose nothing.
        b.skyIsOn = false
        let dark = Lighting.blend(a, b, 0.5, cameraYaws: yaws)
        #expect(!dark.skyIsOn && dark.skyBrightness == 3)
    }

    /// + adds a local bulb where the fill light would be, as far out as the camera, so it
    /// lights a big shape as it does a small one (step 71b-1).
    @Test(.tags(.model)) @MainActor func aNewLightIsALocalBulbOppositeTheSunAsFarOutAsTheCamera() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        state.scene.lighting.sunFollowsCamera = true
        state.scene.placement.position = [1, 0, 0]
        let reach = simd_length(state.scene.camera.position - state.scene.placement.position)
        undoManager.asOneEvent { state.addLight() }
        let bulb = state.scene.lighting.lights[0], fill = Light.fill(for: state.scene.lighting)
        #expect(bulb.kind == .local && bulb.isOn && bulb.followsCamera)
        #expect(bulb.azimuth == fill.azimuth && bulb.elevation == fill.elevation && bulb.brightness == fill.brightness)
        #expect(abs(bulb.localDistance - reach) < 1e-9)
        #expect(bulb.falloff == 0, "near and far alike, so its strength doesn't hang on the shape's size")
        #expect(Light.bulb(for: Lighting(), reach: 1e6).localDistance == Light.localDistanceRange.upperBound)

        // What its tiles go back to doesn't move with the camera or the sun.
        #expect(Light.restingBulb.kind == .local && Light.restingBulb.falloff == bulb.falloff)
    }

    // MARK: A headlight carried ahead of the camera (step 29b)

    @Test(.tags(.model)) func distanceAheadIsSavedClampedBlendedAndNamed() throws {
        let older = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "lights": [{ "kind": "headlight" }] } } }"#
        #expect(try SceneFile.scene(from: Data(older.utf8)).lighting.lights[0].distanceAhead == 0)
        #expect(Light(kind: .headlight, distanceAhead: 9).clamped().distanceAhead == Light.distanceAheadRange.upperBound)
        #expect(Light(kind: .headlight, distanceAhead: -1).clamped().distanceAhead == 0)

        var a = Lighting(), b = Lighting()
        a.lights = [Light(kind: .headlight, distanceAhead: 0)]
        b.lights = [Light(kind: .headlight, distanceAhead: 0.8)]
        #expect(abs(Lighting.blend(a, b, 0.25, cameraYaws: Self.yaws).lights[0].distanceAhead - 0.2) < 1e-12)

        let camera = SceneModel().camera
        #expect(a.describe(.extra(0), seenFrom: camera) == "Headlight 1: at the camera")
        #expect(b.describe(.extra(0), seenFrom: camera) == "Headlight 1: ahead of the camera")
    }

    /// The light sits on the camera's view, the given share of the orbit distance ahead, and its
    /// bulb is as wide as `size` looks from the camera: no width at the camera.
    @Test(.tags(.model)) func theCarriedHeadlightIsPlacedAlongTheView() {
        let camera = OrbitCamera(target: [1, 2, 3], distance: 4, yaw: 30, pitch: 10)
        let atCamera = ExtraLightUniforms(Light(kind: .headlight, size: 30), camera: camera)
        #expect(simd_distance(atCamera.direction, simd_float3(camera.position)) < 1e-6)
        #expect(atCamera.bulbRadius == 0, "old headlights have a size, and must stay points")
        let atTarget = ExtraLightUniforms(Light(kind: .headlight, size: 30, distanceAhead: 1), camera: camera)
        #expect(simd_distance(atTarget.direction, simd_float3(camera.target)) < 1e-5)
        #expect(abs(atTarget.bulbRadius - Float(4 * tan(15 * Double.pi / 180))) < 1e-5)
    }

    /// Carried half-way to the box's middle, a real lamp is that much nearer the face: the face
    /// gets 0.5 × brightness × (5 / (d − 2.5))². And a size changes nothing while at the camera.
    @Test(.tags(.gpu)) @MainActor func aCarriedHeadlightLightsFromWhereItIs() {
        var scene = Self.boxScene()
        let d = Self.distanceToTheFace(scene)
        scene.lighting.lights = [Light(kind: .headlight, size: 0, brightness: 0.1, falloff: 1, distanceAhead: 0.5)]
        let middle = Self.averages(scene, samples: 4)[Self.centre]
        let expected = Float(0.5 * 0.1 * 25 / ((d - 2.5) * (d - 2.5)))
        #expect(abs(middle - expected) / expected < 0.01, "middle \(middle), expected \(expected)")

        scene.lighting.lights = [Self.realLamp]
        let point = Self.averages(scene, samples: 4)
        scene.lighting.lights[0].size = 40
        #expect(Self.averages(scene, samples: 4) == point, "a bulb at the camera is a point whatever its size")
    }

    /// Carried into the shape, the light is shut in: nothing is lit. (Seen in the app as the
    /// picture going dark when Distance pushes the light past a wall.)
    @Test(.tags(.gpu)) @MainActor func aHeadlightInsideTheShapeLightsNothing() {
        var scene = Self.boxScene()
        scene.lighting.lights = [Light(kind: .headlight, brightness: 1, falloff: 0, distanceAhead: 1)]
        #expect(Self.averages(scene, samples: 2).allSatisfy { $0 == 0 }, "the light is at the box's middle, inside it")
    }

    /// The bulb sent to the GPU keeps its width as seen from the camera: twice as far, twice the
    /// radius. (That it softens the shadows was seen on `HeadlightSheets`, not tested.)
    @Test(.tags(.gpu)) func theBulbGrowsWithDistanceAndSize() {
        let camera = SceneModel().camera
        let near = ExtraLightUniforms(Light(kind: .headlight, size: 20, distanceAhead: 0.2), camera: camera)
        let far = ExtraLightUniforms(Light(kind: .headlight, size: 20, distanceAhead: 0.4), camera: camera)
        let wide = ExtraLightUniforms(Light(kind: .headlight, size: 40, distanceAhead: 0.2), camera: camera)
        #expect(abs(far.bulbRadius - 2 * near.bulbRadius) < 1e-6 && wide.bulbRadius > 2 * near.bulbRadius)
    }

    // MARK: Free-standing local lights (step 65b)

    @Test(.tags(.model)) func localLightIsSavedClampedBlendedAndNamed() throws {
        // Older files without localDistance/localRadius pick up defaults cleanly.
        let older = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "lights": [{ "kind": "local" }] } } }"#
        let decoded = try SceneFile.scene(from: Data(older.utf8)).lighting.lights[0]
        #expect(decoded.kind == .local)
        #expect(decoded.localDistance == Light.defaultLocalDistance)
        #expect(decoded.localRadius == Light.defaultLocalRadius)

        // Clamping enforces world-unit bounds.
        let clampedHigh = Light(kind: .local, localDistance: 5e9, localRadius: 9e9).clamped()
        let clampedLow = Light(kind: .local, localDistance: -4, localRadius: -1).clamped()
        #expect(clampedHigh.localDistance == Light.localDistanceRange.upperBound)
        #expect(clampedHigh.localRadius == Light.localRadiusRange.upperBound)
        #expect(clampedLow.localDistance == 0 && clampedLow.localRadius == 0)

        // Same-kind local lights blend distance and radius smoothly; mixed kinds fade through 0 at halfway.
        var a = Lighting(), b = Lighting()
        a.lights = [Light(kind: .local, azimuth: 0, elevation: 0, brightness: 2, localDistance: 2, localRadius: 0.2)]
        b.lights = [Light(kind: .local, azimuth: 80, elevation: 40, brightness: 6, localDistance: 6, localRadius: 1.0)]
        let mid = Lighting.blend(a, b, 0.25, cameraYaws: Self.yaws).lights[0]
        #expect(abs(mid.localDistance - 3.0) < 1e-12)
        #expect(abs(mid.localRadius - 0.4) < 1e-12)

        b.lights = [Light(kind: .directional, brightness: 4)]
        let crossMid = Lighting.blend(a, b, 0.5, cameraYaws: Self.yaws).lights[0]
        #expect(crossMid.brightness == 0, "switching between local and directional fades through 0 without popping")

        let camera = SceneModel().camera
        #expect(a.describe(.extra(0), seenFrom: camera).hasPrefix("Local 1: "))
    }

    @Test(.tags(.model)) @MainActor func localLightAnchorsAroundPlacementAndPlacesAtCamera() {
        let (state, undoManager) = AppState.forTestsWithUndo()

        let camera = OrbitCamera(target: [0.5, -0.2, 0.3], distance: 4.5, yaw: 35, pitch: 20)
        var placement = Placement(position: [1.0, -0.5, 0.25], rotation: .zero, size: 1.4)
        var light = Light(kind: .local, azimuth: 45, elevation: 20, followsCamera: true,
                          localDistance: 3.0, localRadius: 0.3)

        // Uniforms place the bulb spherically around placement.position, with a new light's 2-unit reference distance.
        let u = ExtraLightUniforms(light, camera: camera, placement: placement)
        #expect(u.kind == .local)
        #expect(simd_distance(u.direction, simd_float3(light.localPosition(camera: camera, around: placement.position))) < 1e-5)
        #expect(u.referenceDistance == Float(Light.localReferenceDistance))
        #expect(u.bulbRadius == Float(0.3))

        // Place at camera drops the bulb at camera.position, turns followsCamera off, and is one undo step.
        state.scene.camera = camera
        state.scene.placement = placement
        state.scene.lighting.lights = [light]
        state.viewport.selectedLight = .extra(0)
        #expect(state.draggableLight == .extra(0), "local lights orbit via Move: Light and LightBall")

        let before = state.scene.lighting
        undoManager.asOneEvent { state.placeLightAtCamera(.extra(0)) }
        let placed = state.scene.lighting.lights[0]
        #expect(placed.followsCamera == false, "Place at Camera turns Follows camera off so orbiting leaves the bulb parked")
        let worldPos = placed.localPosition(camera: camera, around: placement.position)
        #expect(simd_distance(worldPos, camera.position) < 1e-9)
        #expect(undoManager.undoActionName == "Place Light at Camera")

        undoManager.undo()
        #expect(state.scene.lighting == before)

        // Edge case: camera sitting right at placement.position puts localDistance at 0 cleanly.
        light.place(at: placement.position, around: placement.position)
        #expect(light.localDistance == 0 && !light.followsCamera)
        #expect(simd_distance(light.localPosition(camera: camera, around: placement.position), placement.position) < 1e-12)
        placement.position = [0, 0, 0]
        #expect(simd_length(light.localPosition(camera: camera, around: placement.position)) < 1e-12)
    }

    /// A local point light follows physical inverse-square fall-off from its world reference
    /// distance (a new light's `Light.localReferenceDistance`), stays invariant when the camera zooms, stops
    /// shadow rays at the bulb, and respects occlusion behind the box.
    @Test(.tags(.gpu)) @MainActor func localLightFollowsInverseSquareFalloffIndependentOfCameraZoom() {
        var scene = Self.boxScene()
        // boxScene() is a box of half-side 1 centered at origin; front face is at z = +1.
        // Camera is at z = +5 looking at origin. Place a local point bulb at z = +3 (2 units from front face).
        scene.lighting.lights = [Light(kind: .local, azimuth: 0, elevation: 0, brightness: 1.6,
                                       falloff: 1, localDistance: 3.0, localRadius: 0)]
        let atTwoUnits = Self.averages(scene, samples: 4)[Self.centre]
        // At distance 2 from the face (= localReferenceDistance), nearness == 1.0 → 0.5 * brightness.
        let expectedAtTwo = Float(0.5 * 1.6)
        #expect(abs(atTwoUnits - expectedAtTwo) / expectedAtTwo < 0.02,
                "at ref distance: got \(atTwoUnits), expected \(expectedAtTwo)")

        // Zoom camera out from 5 to 8: unlike a headlight, a free-standing local light must not change brightness.
        var zoomed = scene
        zoomed.camera.distance = 8
        let afterZoom = Self.averages(zoomed, samples: 4)[Self.centre]
        #expect(abs(afterZoom - atTwoUnits) / atTwoUnits < 0.02,
                "local light brightness shifted on camera zoom: \(atTwoUnits) vs \(afterZoom)")

        // Move the bulb to z = +2 (1 unit from the front face): inverse-square should quadruple brightness.
        var closer = scene
        closer.lighting.lights[0].localDistance = 2.0
        let atOneUnit = Self.averages(closer, samples: 4)[Self.centre]
        let expectedAtOne = Float(0.5 * 1.6 * 4.0)
        #expect(abs(atOneUnit - expectedAtOne) / expectedAtOne < 0.02,
                "at half distance: got \(atOneUnit), expected \(expectedAtOne)")

        // Fall-off 0 removes distance attenuation: 0.5 * brightness at any distance in front of the face.
        var flatFalloff = closer
        flatFalloff.lighting.lights[0].falloff = 0
        let flat = Self.averages(flatFalloff, samples: 4)[Self.centre]
        #expect(abs(flat - expectedAtTwo) / expectedAtTwo < 0.02,
                "falloff 0: got \(flat), expected \(expectedAtTwo)")

        // Behind the box (z = -3): front face is occluded and receives zero light.
        var behind = scene
        behind.lighting.lights[0].azimuth = 180
        #expect(Self.averages(behind, samples: 2).allSatisfy { $0 == 0 }, "occluded local light must not leak through box")

        // Finite bulb radius illuminates cleanly with finite positive radiance.
        var finiteBulb = scene
        finiteBulb.lighting.lights[0].localRadius = 0.4
        let bulbLit = Self.averages(finiteBulb, samples: 8)[Self.centre]
        #expect(bulbLit.isFinite && bulbLit > 0.4 && bulbLit < 1.2)
    }

    /// The middle of the box's front face, lit by one local bulb on the view's axis, `gap`
    /// away from the face. With Full at 20 the old limit, a tenth of Full at, was 2 units.
    @MainActor static func faceLitByALocalBulb(gap: Double, radius: Double, fullAt: Double = 20,
                                    falloff: Double = 1) -> Float {
        var scene = boxScene()
        var bulb = Light(kind: .local, azimuth: 0, elevation: 0, brightness: 0.01,
                         falloff: falloff, localDistance: 1 + gap, localRadius: radius)
        bulb.referenceDistance = fullAt
        scene.lighting.lights = [bulb]
        return averages(scene, samples: 16)[centre]
    }

    /// A local light's inverse square holds down to the bulb's surface, and no further (step
    /// 78-2; until then it stopped a tenth of Full at away, whatever the bulb's size). Grey
    /// 0.5 × brightness 0.01 × (20 / distance)².
    @Test(.tags(.gpu)) @MainActor func aLocalBulbGetsBrighterDownToItsSurfaceAndNoFurther() {
        // A bulb of radius 0.5, 1 unit away: well inside the old limit of 2 units. A face
        // square on to it gets a little less than from a point, its rim being farther off and
        // seen at a slant: the average of cos³ over the disc.
        let outside = Self.faceLitByALocalBulb(gap: 1, radius: 0.5)
        let discShare = 8 * (1 - 1 / 1.25.squareRoot())
        let expectedOutside = Float(0.5 * 0.01 * 400 * discShare)
        #expect(abs(outside - expectedOutside) / expectedOutside < 0.03,
                "outside the bulb: \(outside), expected \(expectedOutside)")

        // Inside a bulb of radius 1.5 the face gets what the bulb's surface gives, (20 / 1.5)²
        // (less the slant of the disc it is sampled as), however deep inside it is.
        let inside = Self.faceLitByALocalBulb(gap: 1, radius: 1.5)
        let deeper = Self.faceLitByALocalBulb(gap: 0.5, radius: 1.5)
        let atTheSurface = Float(0.5 * 0.01 * (20 / 1.5) * (20 / 1.5))
        #expect(inside < atTheSurface && inside > 0.75 * atTheSurface,
                "inside the bulb: \(inside), at its surface \(atTheSurface)")
        // Not brighter, and a little darker only because this small picture starts its shadow
        // rays a coarse step off the face, which slants the disc more the nearer its middle is.
        #expect(deeper < 1.01 * inside && deeper > 0.9 * inside, "deeper inside: \(deeper), against \(inside)")
    }

    /// A point bulb has no surface to stop at: its limit is a hundredth of Full at, 10,000
    /// times the brightness (step 78-2; a tenth and 100 times until then).
    @Test(.tags(.gpu)) @MainActor func aPointBulbStopsGettingBrighterAHundredthOfFullAtAway() {
        let free = Self.faceLitByALocalBulb(gap: 1, radius: 0)
        let expectedFree = Float(0.5 * 0.01 * 400)
        #expect(abs(free - expectedFree) / expectedFree < 0.02, "Full at 20: \(free), expected \(expectedFree)")

        // With Full at 200 the limit is 2 units away, and the face is inside it.
        let limited = Self.faceLitByALocalBulb(gap: 1, radius: 0, fullAt: 200)
        let limit = Float(0.5 * 0.01 * 10_000)
        #expect(abs(limited - limit) / limit < 0.02, "Full at 200: \(limited), limit \(limit)")
    }

    /// A carried headlight's bulb is sampled and limited as a local bulb is (step 78-2): it
    /// lights the box's face as a local bulb of the same size in the same place, with Full at
    /// the camera's orbit distance, does. Two faults this catches in the headlight: its old
    /// limit a tenth of the orbit distance away; and the outside review's T2 #2, where the
    /// whole ball was sampled, its far side and the part behind the face too, so a face
    /// nearer than the bulb's radius got well under half its light.
    @Test(.tags(.gpu), arguments: [
        (0.25, 0.0, 1.0),  // a point, nearer than a tenth of the orbit distance
        (0.5, 45.0, 0.0),  // the face inside a wide bulb, Fall-off 0: the sampling alone
        (0.5, 45.0, 1.0),  // and with the inverse square, stopped at the bulb's surface
    ])
    @MainActor func aCarriedHeadlightLightsAsALocalBulbInItsPlaceDoes(gap: Double, size: Double, falloff: Double) {
        // The camera is 4 from the face and orbits 5 away.
        var scene = Self.boxScene()
        var lamp = Light(kind: .headlight, brightness: 0.01, falloff: falloff)
        lamp.distanceAhead = (4 - gap) / 5
        lamp.size = size
        scene.lighting.lights = [lamp]
        let headlight = Self.averages(scene, samples: 16)[Self.centre]

        let radius = (4 - gap) * tan((size / 2).radians)
        let local = Self.faceLitByALocalBulb(gap: gap, radius: radius, fullAt: 5, falloff: falloff)
        #expect(local > 0.003, "the local bulb lights the face")
        #expect(abs(headlight - local) / local < 0.01, "headlight \(headlight), local bulb \(local)")
    }

    // MARK: A local light's aim and beam (step 81-1)

    /// Before step 81-1 only a headlight had a beam. A local or directional light in an older
    /// file may still carry beam numbers that showed nowhere: it stays all round. A file with
    /// an aim is a new one, and its beam is meant.
    @Test(.tags(.model)) func aLocalLightFromBeforeTheBeamStaysAllRound() throws {
        func lights(_ json: String) throws -> [Light] {
            let file = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "lights": ["# + json + "] } } }"
            return try SceneFile.scene(from: Data(file.utf8)).lighting.lights
        }
        let older = try lights(#"{ "kind": "local", "beamWidth": 40 }, { "kind": "directional", "beamWidth": 40 }, { "kind": "headlight", "beamWidth": 40 }"#)
        #expect(older.map(\.beamWidth) == [360, 360, 40] && !older[0].hasBeam)
        let newer = try #require(try lights(#"{ "kind": "local", "beamWidth": 40, "aimOffset": [0.5, -1, 2] }"#).first)
        #expect(newer.beamWidth == 40 && newer.hasBeam && newer.aimOffset == [0.5, -1, 2])

        // Saved and opened again it is the same light.
        let scene = SceneModel(lighting: Lighting(lights: [newer]))
        #expect(try SceneFile.scene(from: SceneFile.data(for: scene)).lighting.lights == [newer])

        let wild = Light(kind: .local, aimOffset: [1e9, -1e9, 3]).clamped()
        #expect(wild.aimOffset == [100_000, -100_000, 3])
        #expect(Light(kind: .local, aimOffset: [.nan, 1, 1]).clamped().aimOffset == .zero,
                "not a number aims at the middle, not at the range's end")
    }

    /// The GPU gets a local light's beam as it gets a headlight's: the same two cones, about
    /// the way from the bulb to its aim. All round, or standing on its own aim, it has none.
    @Test(.tags(.model)) func theGPUGetsALocalLightsBeamAboutTheWayToItsAim() {
        let camera = OrbitCamera(target: [0.5, -0.2, 0.3], distance: 4.5, yaw: 35, pitch: 20)
        let placement = Placement(position: [1, -0.5, 0.25])
        var spot = Light(kind: .local, azimuth: 40, elevation: 25, beamWidth: 60, beamEdge: 0.4, localDistance: 3)
        spot.aimOffset = [0.2, 0.6, -0.4]
        let sent = ExtraLightUniforms(spot, camera: camera, placement: placement)
        let headlight = ExtraLightUniforms(Light(kind: .headlight, beamWidth: 60, beamEdge: 0.4), camera: camera)
        #expect(sent.beamCosOuter == headlight.beamCosOuter && sent.beamCosInner == headlight.beamCosInner)
        let toAim = simd_normalize(placement.position + spot.aimOffset
                                   - spot.localPosition(camera: camera, around: placement.position))
        #expect(simd_distance(sent.axis, simd_float3(toAim)) < 1e-6)

        // Aimed at the middle (the start), the beam points back along the way to the bulb.
        spot.aimOffset = .zero
        let atMiddle = ExtraLightUniforms(spot, camera: camera, placement: placement)
        #expect(simd_distance(atMiddle.axis, -simd_float3(spot.direction(cameraYaw: camera.yaw))) < 1e-6)

        var allRound = spot
        allRound.beamWidth = Light.allRoundBeam
        var onItsAim = spot
        onItsAim.localDistance = 0
        for light in [allRound, onItsAim] {
            let none = ExtraLightUniforms(light, camera: camera, placement: placement)
            #expect(none.beamCosOuter < -1 && none.beamCosInner < -1, "no beam: the shader skips it")
        }
    }

    /// A local spotlight where a headlight is, aimed the way the camera looks, lights what that
    /// headlight's beam does; aimed half a unit to the right on the face, its pool of light is
    /// there (14 pixels right of the middle: the face is 4 away and a pixel 0.51° wide).
    @Test(.tags(.gpu)) @MainActor func aLocalSpotlightLightsAsAHeadlightsBeamDoesAndFollowsItsAim() {
        var scene = Self.boxScene()
        var lamp = Self.realLamp
        (lamp.beamWidth, lamp.beamEdge) = (16, 0.5)
        scene.lighting.lights = [lamp]
        let headlight = Self.averages(scene, samples: 16)

        let camera = scene.camera, centre = scene.placement.position
        var spot = Light(kind: .local, brightness: lamp.brightness, beamWidth: 16, beamEdge: 0.5, falloff: 1,
                         localRadius: 0, referenceDistance: camera.distance)
        spot.place(at: camera.position, around: centre)
        spot.aim(at: camera.target, camera: camera, around: centre)
        scene.lighting.lights = [spot]
        let local = Self.averages(scene, samples: 16)
        let worst = zip(headlight, local).map { abs($0 - $1) }.max() ?? 0
        #expect(headlight[Self.centre] > 0.05 && headlight[0] == 0, "the beam lights the middle and not the corner")
        #expect(worst < 1e-4, "differ by up to \(worst)")

        spot.aim(at: camera.position + 4 * camera.forward + 0.5 * camera.right, camera: camera, around: centre)
        scene.lighting.lights = [spot]
        let aside = Self.averages(scene, samples: 16)
        var weight = 0.0, column = 0.0
        for index in aside.indices {
            weight += Double(aside[index])
            column += Double(aside[index]) * (Double(index % Self.width) + 0.5)
        }
        #expect(weight.isFinite && weight > 0, "the aimed beam lights the face")
        #expect(abs(column / weight - (Double(Self.width) / 2 + 14)) < 2,
                "the pool's middle is at column \(column / weight)")
    }

    /// Aim Here points the beam at the point the camera orbits and Aim at Center back at the
    /// shape's middle, each one undo step; Place at Camera leaves the bulb shining where the
    /// camera looks.
    @Test(.tags(.model)) @MainActor func aimHereAndAimAtCenterAreOneUndoStepEach() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        let camera = OrbitCamera(target: [0.5, -0.2, 0.3], distance: 4.5, yaw: 35, pitch: 20)
        let centre = SIMD3<Double>(1, -0.5, 0.25)
        state.scene.camera = camera
        state.scene.placement = Placement(position: centre)
        state.scene.lighting.lights = [Light(kind: .local, azimuth: 40, elevation: 25, followsCamera: true,
                                             beamWidth: 50, localDistance: 3)]
        let before = state.scene.lighting
        #expect(simd_distance(before.lights[0].aimPoint(camera: camera, around: centre), centre) < 1e-12)

        undoManager.asOneEvent { state.aimLightHere(.extra(0)) }
        let aimed = state.scene.lighting.lights[0]
        #expect(simd_distance(aimed.aimPoint(camera: camera, around: centre), camera.target) < 1e-9)
        #expect(undoManager.undoActionName == "Aim Light Here")
        // The bulb stays, to rounding: its numbers are written again, counted from the new aim
        // (step 82-2; until then aiming didn't touch them, and this was exact).
        #expect(simd_distance(aimed.localPosition(camera: camera, around: centre),
                              before.lights[0].localPosition(camera: camera, around: centre)) < 1e-12)

        undoManager.asOneEvent { state.placeLightAtCamera(.extra(0)) }
        let placed = state.scene.lighting.lights[0]
        #expect(simd_distance(placed.beamAxis(camera: camera, around: centre) ?? .zero, camera.forward) < 1e-9)

        undoManager.asOneEvent { state.aimLightAtCentre(.extra(0)) }
        #expect(state.scene.lighting.lights[0].aimOffset == .zero && undoManager.undoActionName == "Aim Light at Center")
        undoManager.undo()
        #expect(state.scene.lighting.lights[0] == placed)
        undoManager.undo()
        undoManager.undo()
        #expect(state.scene.lighting == before)
    }
}
