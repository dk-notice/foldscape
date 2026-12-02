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
        let state = AppState(presetLibrary: PresetLibrary(
            builtInFolder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets"),
            userFolder: FileManager.default.temporaryDirectory.appending(path: "FoldscapeNoPresets")))
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        state.undoManager = undoManager
        func asOneEvent(_ edit: () -> Void) {
            undoManager.beginUndoGrouping(); edit(); undoManager.endUndoGrouping()
        }

        asOneEvent { state.addLight(.directional) }
        asOneEvent { state.addLight(.headlight) }
        #expect(state.scene.lighting.lights.map(\.kind) == [.directional, .headlight])
        #expect(state.shownLightIndex == 1)
        asOneEvent { state.removeLight(at: 0) }
        #expect(state.scene.lighting.lights.map(\.kind) == [.headlight])
        undoManager.undo()
        #expect(state.scene.lighting.lights.map(\.kind) == [.directional, .headlight])
        undoManager.undo()
        #expect(state.scene.lighting.lights.count == 1)
        undoManager.undo()
        #expect(state.scene.lighting.lights.isEmpty)
        #expect(state.shownLightIndex == nil)

        for _ in 0..<5 { asOneEvent { state.addLight(.directional) } }
        #expect(state.scene.lighting.lights.count == Lighting.maxExtraLights)
        #expect(!state.canAddLight)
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
        var sums = [Float](repeating: 0, count: width * height * 4)
        texture.getBytes(&sums, bytesPerRow: width * 4 * MemoryLayout<Float>.stride,
                         from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return (0..<width * height).map { pixel in
            (sums[4 * pixel] + sums[4 * pixel + 1] + sums[4 * pixel + 2]) / Float(3 * samples)
        }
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
        let worst = zip(a, b).map { abs($0 - $1) }.max()!
        #expect(a.max()! > 0.3, "the sun lit nothing")
        #expect(worst < 1e-4, "differ by up to \(worst)")
    }

    /// The step's "done when": a headlight alone (no sun, no sky) lights the face it looks at,
    /// as bright as its setting at the orbit distance times the inverse square: 0.5 grey × 1.5 ×
    /// (5 / d)² in the middle of the picture, d being how far away the face is (the surface probe
    /// measures it).
    @Test func headlightLightsWhatTheCameraSeesWithInverseSquareFalloff() {
        var scene = Self.boxScene()
        scene.lighting.lights = [.headlight]
        let values = Self.averages(scene, samples: 4)
        let centre = (Self.height / 2) * Self.width + Self.width / 2
        let middle = values[centre]
        let probe = Self.renderer.renderAccumulation(width: Self.width, height: Self.height, samples: 1,
                                                     scene: scene, debugView: .focusProbe)
        var distances = [Float](repeating: 0, count: Self.width * Self.height * 4)
        probe.getBytes(&distances, bytesPerRow: Self.width * 4 * MemoryLayout<Float>.stride,
                       from: MTLRegionMake2D(0, 0, Self.width, Self.height), mipmapLevel: 0)
        let d = Double(distances[4 * centre])
        #expect(d > 1 && d < 5, "the face is \(d) away")
        let expected = Float(0.5 * Light.headlight.brightness * 25 / (d * d))
        #expect(abs(middle - expected) / expected < 0.01, "middle \(middle), expected \(expected)")
        #expect(values[0] == 0, "the sky is black without a sky")

        scene.lighting.lights = []
        #expect(Self.averages(scene, samples: 1).max()! == 0, "no light, no picture")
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
        var sums = [Float](repeating: 0, count: Self.width * Self.height * 4)
        texture.getBytes(&sums, bytesPerRow: Self.width * 4 * MemoryLayout<Float>.stride,
                         from: MTLRegionMake2D(0, 0, Self.width, Self.height), mipmapLevel: 0)
        let middle = 4 * ((Self.height / 2) * Self.width + Self.width / 2)
        // The front face faces the camera: both lights reach it at 30° from its normal.
        #expect(sums[middle] > 0.1 && sums[middle + 2] > 0.1, "red \(sums[middle]), blue \(sums[middle + 2])")
        #expect(sums[middle + 1] == 0, "no green light anywhere")
    }
}
