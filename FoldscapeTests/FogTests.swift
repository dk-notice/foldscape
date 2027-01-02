import Foundation
import Metal
import Testing
import simd
@testable import Foldscape

/// Step 25a: fog and the sun's halo as settings of the light: saved, clamped, blended.
@Suite(.tags(.model))
nonisolated struct FogModelTests {
    static let shown = Fog(isShown: true, distance: 20, hug: 2)
    /// Three different camera distances: two fogs held alike blend the same whatever they are.
    static let cameras = (a: 3.0, b: 0.2, mix: 1.0)

    /// A file from before step 25a has no fog and the reference's halo.
    @Test func olderFilesHaveNoFogAndTheOldHalo() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lighting": { "bounces": 2 } } }"#
        let lighting = try SceneFile.scene(from: Data(json.utf8)).lighting
        #expect(lighting.fog == Fog())
        #expect(lighting.fog.isShown == false)
        #expect(lighting.haloStrength == 1)
        #expect(abs(lighting.haloPower - 24) < 1e-9)
    }

    @Test func badValuesAreClampedOnLoad() throws {
        let json = #"""
        { "format": "foldscape-scene", "version": 1, "scene": { "lighting": {
            "haloStrength": -3, "haloSize": 400,
            "fog": { "isShown": true, "distance": 0, "hug": 99, "amount": 3, "scatter": 5, "anisotropy": 2,
                     "tintAmount": 7, "tint": [3, -1, 0.5], "tintBrightness": 99, "start": -2,
                     "scalesWithCamera": true } } } }
        """#
        let lighting = try SceneFile.scene(from: Data(json.utf8)).lighting
        #expect(lighting.haloStrength == 0)
        #expect(lighting.haloSize == Lighting.haloSizeRange.upperBound)
        #expect(lighting.fog == Fog(isShown: true, distance: Fog.distanceRange.lowerBound,
                                    hug: Fog.hugRange.upperBound, amount: 1,
                                    scatter: Fog.scatterRange.upperBound,
                                    anisotropy: Fog.anisotropyRange.upperBound,
                                    tintAmount: 1, tint: [1, 0, 0.5],
                                    tintBrightness: Fog.tintBrightnessRange.upperBound, start: 0,
                                    scalesWithCamera: true))
    }

    /// Half dissolved at the far distance: ln 2 / distance × amount.
    @Test func densityHalvesTheLightAtTheDistance() {
        let density = Self.shown.density(cameraDistance: 3)
        #expect(abs(density * 20 - log(2)) < 1e-12, "in world units, whatever the camera's distance")
        var thin = Self.shown
        thin.amount = 0.25
        #expect(abs(thin.density(cameraDistance: 3) - density / 4) < 1e-12)
        #expect(Fog().density(cameraDistance: 3) == 0)
    }

    /// Scaled with the camera (step 88), Distance and Hug ground count in camera distances:
    /// half hidden at distance × the camera's, and thinning over that much height. Switching
    /// rewrites both numbers, so the fog the renderer gets is the one it had.
    @Test func aFogThatScalesWithTheCameraCountsInCameraDistances() {
        var scaled = Self.shown
        scaled.scalesWithCamera = true
        #expect(abs(scaled.density(cameraDistance: 0.5) * 20 * 0.5 - log(2)) < 1e-12)
        #expect(scaled.falloff(cameraDistance: 0.5) == 4)

        // Within the tiles' ranges at both zooms; past them the numbers are held there.
        for camera in [0.05, 4.0] {
            let switched = Self.shown.scalingWithCamera(true, cameraDistance: camera)
            #expect(switched.scalesWithCamera && switched.distance != Self.shown.distance)
            #expect(abs(switched.density(cameraDistance: camera) / Self.shown.density(cameraDistance: camera) - 1) < 1e-12)
            #expect(abs(switched.falloff(cameraDistance: camera) / Self.shown.falloff(cameraDistance: camera) - 1) < 1e-12)
            let back = switched.scalingWithCamera(false, cameraDistance: camera)
            #expect(abs(back.distance - 20) < 1e-9 && abs(back.hug - 2) < 1e-9 && !back.scalesWithCamera)
        }
        #expect(Self.shown.scalingWithCamera(false, cameraDistance: 3) == Self.shown)
    }

    /// One end scales with the camera and the other doesn't: the fog's thickness and its
    /// thinning with height move steadily between the two ends' while the camera moves too,
    /// and don't jump where the switch flips, at the halfway point.
    @Test func aBlendBetweenAScaledAndAWorldFogNeverJumps() {
        let world = Fog(isShown: true, distance: 12, hug: 1)
        let scaled = Fog(isShown: true, distance: 2, hug: 3, scalesWithCamera: true)
        let cameras = (a: 6.0, b: 0.5)
        func mix(_ t: Double) -> (fog: Fog, density: Double, falloff: Double) {
            let camera = Blend.logScale(cameras.a, cameras.b, t)
            let fog = Fog.blend(world, scaled, t, cameraDistances: (cameras.a, cameras.b, camera))
            return (fog, fog.density(cameraDistance: camera), fog.falloff(cameraDistance: camera))
        }
        #expect(mix(0).fog == world && mix(1).fog == scaled)
        #expect(!mix(0.499).fog.scalesWithCamera && mix(0.501).fog.scalesWithCamera)
        // Thicker and hugging more at the scaled end here: both rise all the way.
        let steps = stride(from: 0.0, through: 1.0, by: 0.01).map(mix)
        #expect(zip(steps, steps.dropFirst()).allSatisfy { $0.density < $1.density && $0.falloff < $1.falloff })
        let (before, after) = (mix(0.4999), mix(0.5001))
        #expect(abs(after.density / before.density - 1) < 0.01 && abs(after.falloff / before.falloff - 1) < 0.01)
    }

    /// On the Timeline the Sky track holds no camera: between a key with a world fog and one
    /// with a scaled fog, the blend reads the Camera track's camera at each key's time and now.
    /// Here the two keys are the same haze in the frame (half hidden two camera distances
    /// out), so it stays that all the way in, through the switch's flip.
    @Test func skyKeysHeldDifferentlyBlendWithTheCameraTracksCamera() {
        let live = SceneModel()
        var timeline = Timeline()
        var view = live
        view.camera.distance = 6
        timeline.addKey(view, at: 0, in: [.camera])
        view.camera.distance = 0.5
        timeline.addKey(view, at: 4, in: [.camera])
        var foggy = live
        foggy.lighting.fog = Fog(isShown: true, distance: 12, hug: 0.5)
        timeline.addKey(foggy, at: 0, in: [.sky])
        foggy.lighting.fog = Fog(isShown: true, distance: 2, hug: 3, scalesWithCamera: true)
        timeline.addKey(foggy, at: 4, in: [.sky])

        for time in [0.0, 1, 1.9, 2.1, 3, 4] {
            let scene = timeline.scene(at: time, over: live)
            let camera = scene.camera.distance, fog = scene.lighting.fog
            #expect(abs(fog.density(cameraDistance: camera) * camera * 2 / log(2) - 1) < 1e-9, "thickness at \(time)")
            #expect(abs(fog.falloff(cameraDistance: camera) * camera / 3 - 1) < 1e-9, "hug at \(time)")
        }
    }

    @Test func twoFogsBlendDistanceOnALogScale() {
        let a = Fog(isShown: true, distance: 10, hug: 0, scatter: 0.2, anisotropy: 0.2)
        let b = Fog(isShown: true, distance: 40, hug: 4, scatter: 0.8, anisotropy: 0.8)
        let mix = Fog.blend(a, b, 0.5, cameraDistances: Self.cameras)
        #expect(abs(mix.distance - 20) < 1e-9)
        #expect(mix.hug == 2)
        #expect(abs(mix.scatter - 0.5) < 1e-9)
        #expect(abs(mix.anisotropy - 0.5) < 1e-9)
        #expect(Fog.blend(a, a, 0.3, cameraDistances: Self.cameras) == a)

        // When only one end has light shafts, its anisotropy is kept instead of drifting toward the off end.
        let plain = Fog(isShown: true, distance: 10, hug: 0, scatter: 0, anisotropy: -0.5)
        let shafts = Fog(isShown: true, distance: 10, hug: 0, scatter: 1, anisotropy: 0.85)
        let fadingIn = Fog.blend(plain, shafts, 0.25, cameraDistances: Self.cameras)
        #expect(abs(fadingIn.scatter - 0.25) < 1e-9)
        #expect(abs(fadingIn.anisotropy - 0.85) < 1e-9)
    }

    /// The tint comes in by its amount, and its colour and brightness are the end's that uses
    /// them: a fog with no tint holds a colour that shows nowhere, and blending towards it
    /// would stain the other end's on the way (step 87). The start blends straight.
    @Test func aTintFadesInByItsAmountAndKeepsItsColour() {
        let plain = Fog(isShown: true, tint: [0, 1, 0], tintBrightness: 5)
        let amber = Fog(isShown: true, tintAmount: 0.8, tint: [1, 0.6, 0.2], tintBrightness: 2, start: 1)
        let mix = Fog.blend(plain, amber, 0.25, cameraDistances: Self.cameras)
        #expect(abs(mix.tintAmount - 0.2) < 1e-12 && abs(mix.start - 0.25) < 1e-12)
        #expect(mix.tint == amber.tint && mix.tintBrightness == amber.tintBrightness)

        var blue = amber
        blue.tint = [0.2, 0.6, 1]
        blue.tintBrightness = 4
        let between = Fog.blend(amber, blue, 0.5, cameraDistances: Self.cameras)
        #expect(simd_distance(between.tint, [0.6, 0.6, 0.6]) < 1e-12 && abs(between.tintBrightness - 3) < 1e-12)
    }

    /// Fog on one end only thins in, and the light's halo blends straight.
    @Test func fogOnOneEndThinsIn() {
        var a = Lighting(), b = Lighting()
        b.fog = Self.shown
        b.haloStrength = 3
        let mix = Lighting.blend(a, b, 0.25, cameraYaws: (0, 0, 0))
        #expect(mix.fog.isShown && mix.fog.distance == 20 && mix.fog.amount == 0.25)
        #expect(mix.haloStrength == 1.5)
        a.fog = Self.shown
        #expect(Lighting.blend(a, b, 0.25, cameraYaws: (0, 0, 0)).fog == Self.shown)
        #expect(Lighting.blend(a, Lighting(), 0.25, cameraYaws: (0, 0, 0)).fog.amount == 0.75)
    }

    /// The renderer's copy: density from the model, thickest at the ground's height.
    @Test func uniforms() {
        var shown = Self.shown
        shown.scatter = 0.75
        shown.anisotropy = 0.8
        let fog = FogUniforms(shown, groundHeight: -1.5, cameraDistance: 4)
        #expect(abs(fog.density - Float(log(2.0) / 20)) < 1e-7)
        #expect(fog.falloff == 2 && fog.height == -1.5)
        #expect(fog.scatter == 0.75 && fog.anisotropy == 0.8)
        #expect(FogUniforms(Fog(), groundHeight: 0, cameraDistance: 4).density == 0)
        #expect(fog.start == 0, "no start of its own: at the lens, whatever the camera's distance")

        // The start is in camera distances (step 87); the tint goes as light, colour × brightness.
        var scene = SceneModel()
        scene.camera.distance = 4
        scene.lighting.fog = Fog(isShown: true, tintAmount: 0.5, tint: [1, 0.5, 0.25], tintBrightness: 2, start: 1.5)
        let lighting = LightingUniforms(scene)
        #expect(lighting.fog.start == 6)
        #expect(lighting.fogTint == SIMD4<Float>(2, 1, 0.5, 0.5))
        #expect(LightingUniforms(SceneModel()).fogTint.w == 0)

        // Scaled with the camera (step 88), the shader still gets world units: the fog of
        // distance 2 seen from 4 away is the world fog of distance 8, hugging a quarter as much.
        var scaled = Self.shown
        (scaled.distance, scaled.scalesWithCamera) = (2, true)
        let sent = FogUniforms(scaled, groundHeight: 0, cameraDistance: 4)
        #expect(abs(sent.density - Float(log(2.0) / 8)) < 1e-7 && sent.falloff == 0.5)
    }
}

/// Step 25a: fog and halo in the picture (`Fog.h`, `sky()` in `PathTracer.h`). The box over the
/// ground of `GroundTests`, under a white sky, so the fog's colour is 1 and every expected value
/// is arithmetic.
@Suite(.tags(.gpu))
@MainActor
struct FogRenderTests {
    /// The share of light that crosses fog from `origin` to `point`: the integral of
    /// density · e^(−hug · (y − height)) along the way, in steps (a check on Fog.h's closed form).
    nonisolated static func clearance(_ fog: Fog, groundHeight: Double, from origin: SIMD3<Double>, to point: SIMD3<Double>) -> Double {
        let steps = 10_000
        let length = simd_length(point - origin)
        var depth = 0.0
        for i in 0..<steps {
            let y = origin.y + (point.y - origin.y) * (Double(i) + 0.5) / Double(steps)
            // World units: these fogs don't scale with the camera, so its distance is no matter.
            let thickness: Double = fog.density(cameraDistance: 1) * exp(-fog.hug * (y - groundHeight))
            depth += thickness * length / Double(steps)
        }
        return exp(-depth)
    }

    /// A ground point seen through fog: its own light × clearance, plus the white sky × the rest.
    /// Even fog and fog hugging the ground both.
    @Test(arguments: [0.0, 0.3])
    func fogMixesTheSkyIn(hug: Double) {
        var scene = GroundTests.skyLitScene()
        let point = GroundTests.onGround(-6, 3)
        let pixel = GroundTests.pixel(of: point, camera: scene.camera)
        let clear = GroundTests.sharedAverages(scene, ground: GroundTests.ground(), samples: 128)[pixel]

        scene.lighting.fog = Fog(isShown: true, distance: 12, hug: hug)
        let fogged = GroundTests.averages(scene, ground: GroundTests.ground(), samples: 128)[pixel]
        let c = Self.clearance(scene.lighting.fog, groundHeight: Double(GroundTests.groundHeight),
                               from: scene.camera.position, to: point)
        #expect((0.1...0.9).contains(c), "the test wants a middling fog, got clearance \(c)")
        let expected = Float(Double(clear) * c + (1 - c))
        #expect(abs(fogged - expected) < 0.02, "fogged \(fogged), expected \(expected) (clearance \(c))")
    }

    /// The fog's own colour (step 87): what the fog hides becomes the sky's white taken towards
    /// the tint by its amount. At amount 1 the sky no longer counts, which is the fog that
    /// shows on a black backdrop.
    @Test(arguments: [0.5, 1.0])
    func aTintedFogMixesItsOwnColourIn(amount: Double) {
        var scene = GroundTests.skyLitScene()
        let point = GroundTests.onGround(-6, 3)
        let pixel = GroundTests.pixel(of: point, camera: scene.camera)
        let clear = GroundTests.sharedAverages(scene, ground: GroundTests.ground(), samples: 128)[pixel]

        scene.lighting.fog = Fog(isShown: true, distance: 12, tintAmount: amount, tint: [0.1, 0.1, 0.1], tintBrightness: 3)
        let fogged = GroundTests.averages(scene, ground: GroundTests.ground(), samples: 128)[pixel]
        let c = Self.clearance(scene.lighting.fog, groundHeight: Double(GroundTests.groundHeight),
                               from: scene.camera.position, to: point)
        let fogColour = 1 + (0.3 - 1) * amount
        let expected = Float(Double(clear) * c + (1 - c) * fogColour)
        #expect(abs(fogged - expected) < 0.02, "fogged \(fogged), expected \(expected) (clearance \(c))")
    }

    /// The fog begins its Start along the ray, in camera distances (step 87): a surface nearer
    /// than that is as clear as with no fog, and one further is hidden by the fog from the
    /// start on only. With fog hugging the ground, so the moved origin's height counts.
    @Test func fogBeginsAtItsStart() {
        var scene = GroundTests.skyLitScene()
        let point = GroundTests.onGround(-6, 3)
        let pixel = GroundTests.pixel(of: point, camera: scene.camera)
        let clear = GroundTests.sharedAverages(scene, ground: GroundTests.ground(), samples: 128)[pixel]
        let away = simd_length(point - scene.camera.position)

        scene.lighting.fog = Fog(isShown: true, distance: 10, hug: 0.05, start: 0.5 * away / scene.camera.distance)
        let halfWay = scene.camera.position + 0.5 * (point - scene.camera.position)
        let c = Self.clearance(scene.lighting.fog, groundHeight: Double(GroundTests.groundHeight), from: halfWay, to: point)
        let whole = Self.clearance(scene.lighting.fog, groundHeight: Double(GroundTests.groundHeight),
                                   from: scene.camera.position, to: point)
        #expect((0.1...0.9).contains(c) && c - whole > 0.05,
                "the test wants a middling fog that the start visibly thins, got \(c) against \(whole)")
        let fogged = GroundTests.averages(scene, ground: GroundTests.ground(), samples: 128)[pixel]
        let expected = Float(Double(clear) * c + (1 - c))
        #expect(abs(fogged - expected) < 0.02, "fogged \(fogged), expected \(expected) (clearance \(c))")

        scene.lighting.fog.start = 1.5 * away / scene.camera.distance
        let behind = GroundTests.averages(scene, ground: GroundTests.ground(), samples: 128)[pixel]
        #expect(abs(behind - clear) < 1e-5, "nearer than the start nothing is hidden: \(behind) against \(clear)")
    }

    /// Looking level at an endless ground under a sky that fades from white at the horizon to dark
    /// overhead: without fog the ground meets the sky in a hard line, with fog the ground just below
    /// the horizon matches the sky just above it.
    @Test func fogHidesTheHorizonLine() {
        var scene = GroundTests.skyLitScene()
        scene.camera = OrbitCamera(target: [0, 0, 0], distance: 14, yaw: -30, pitch: 0, fieldOfView: 50)
        scene.lighting.skyHorizon = [1, 1, 1]
        scene.lighting.skyZenith = [0.2, 0.2, 0.2]
        let column = 5  // well left of the box
        let below = 47 * GroundTests.width + column, above = 42 * GroundTests.width + column

        let clear = GroundTests.averages(scene, ground: GroundTests.ground(), samples: 32)
        #expect(clear[above] - clear[below] > 0.2, "no hard horizon without fog: \(clear[above]) / \(clear[below])")

        scene.lighting.fog = Fog(isShown: true, distance: 10)
        let fogged = GroundTests.averages(scene, ground: GroundTests.ground(), samples: 32)
        #expect(abs(fogged[above] - fogged[below]) < 0.05, "horizon line still shows: \(fogged[above]) / \(fogged[below])")
        #expect(fogged[above] == clear[above], "the sky itself is never fogged")
    }

    /// A white box in a white world disappears with fog too: the fog is white there.
    @Test func furnaceWithFog() throws {
        var scene = FurnaceTests.furnace(FurnaceTests.box)
        scene.lighting.fog = Fog(isShown: true, distance: 3, hug: 0.5)
        let values = FurnaceTests.averages(scene)
        try FurnaceTests.expectDisappears(values)
    }

    /// Looking into the sun with no sky: the sky shows the halo alone. Strength 0 removes it;
    /// a bigger halo is brighter away from the sun's middle.
    @Test func haloSettings() {
        var scene = GroundTests.sunLitScene()
        scene.camera = OrbitCamera(target: [0, 0, 0], distance: 14, yaw: -30, pitch: 0, fieldOfView: 50)
        scene.lighting.sunFollowsCamera = true
        scene.lighting.sunAzimuth = 180  // straight ahead
        scene.lighting.sunElevation = 15
        let pixel = 2 * GroundTests.width + 5  // top left: some 30° from the sun

        let normal = GroundTests.averages(scene, ground: nil, samples: 1)[pixel]
        #expect(normal > 0)
        scene.lighting.haloStrength = 0
        #expect(GroundTests.averages(scene, ground: nil, samples: 1)[pixel] == 0)
        scene.lighting.haloStrength = 1
        scene.lighting.haloSize = 30
        #expect(GroundTests.averages(scene, ground: nil, samples: 1)[pixel] > 5 * normal)
    }

    /// The thickest fog the model allows (step 71-3 lowered the floor to 0.01, a density near
    /// 70 a unit), with and without light shafts, hugging the ground or not: every pixel is
    /// still a number, and no brighter than the white sky and the sun's shafts could make it.
    @Test(arguments: [0.0, 0.8], [0.0, 2.0])
    func theThickestFogStillRendersNumbers(scatter: Double, hug: Double) {
        var scene = GroundTests.sunLitScene()
        scene.lighting.fog = Fog(isShown: true, distance: Fog.distanceRange.lowerBound, hug: hug,
                                 scatter: scatter, anisotropy: 0.6)
        let pixels = GroundTests.averages(scene.clamped(), ground: GroundTests.ground(), samples: 16)
        let broken = pixels.filter { !$0.isFinite || $0 < 0 || $0 > 100 }
        #expect(broken.isEmpty, "\(broken.count) of \(pixels.count) pixels broken, e.g. \(broken.prefix(3))")
    }

    /// Volumetric sun shafts brighten open haze on sky-miss rays and ground hits, cast a darker
    /// shadow behind a solid box, and peak more strongly in the forward direction at higher anisotropy.
    @Test func volumetricSunShaftsBrightenHazeAndCastShadows() {
        var scene = GroundTests.sunLitScene()
        scene.camera = OrbitCamera(target: [0, 0, 0], distance: 8, yaw: 0, pitch: 8, fieldOfView: 50)
        scene.lighting.skyBrightness = 0
        scene.lighting.haloStrength = 0
        scene.lighting.sunFollowsCamera = true
        scene.lighting.sunAzimuth = 180  // directly ahead, backlighting the box
        scene.lighting.sunElevation = 10
        scene.lighting.sunBrightness = 4
        scene.lighting.fog = Fog(isShown: true, distance: 12, hug: 0, scatter: 0, anisotropy: 0.6)

        // Open sky pixel well left of the box, and a pixel on the box's dark backlit front face.
        let openSkyPixel = 10 * GroundTests.width + 6
        let boxCenterPixel = (GroundTests.height / 2) * GroundTests.width + (GroundTests.width / 2)

        let noShafts = GroundTests.averages(scene, ground: nil, samples: 32)
        #expect(noShafts[openSkyPixel] == 0, "black sky without halo or shafts should be 0")
        #expect(noShafts[boxCenterPixel] == 0, "backlit face with black sky and no shafts should be 0")

        scene.lighting.fog.scatter = 0.8
        scene.lighting.fog.anisotropy = 0.0
        let isotropic = GroundTests.averages(scene, ground: nil, samples: 64)
        #expect(isotropic[openSkyPixel] > 0.1, "open sky haze should scatter sunlight: \(isotropic[openSkyPixel])")
        #expect(isotropic[openSkyPixel] > isotropic[boxCenterPixel] * 1.3,
                "shadow behind the box should stay dimmer than open shafts: open \(isotropic[openSkyPixel]) vs box \(isotropic[boxCenterPixel])")

        scene.lighting.fog.anisotropy = 0.8
        let forward = GroundTests.averages(scene, ground: nil, samples: 64)
        #expect(forward[openSkyPixel] > isotropic[openSkyPixel] * 3.0,
                "higher anisotropy should concentrate forward shafts: forward \(forward[openSkyPixel]) vs iso \(isotropic[openSkyPixel])")
    }

    /// Free-standing local lights and headlights scatter visibly in volumetric fog, even on rays
    /// that miss the shape against a black sky.
    @Test func volumetricFogScattersExtraLights() {
        var scene = GroundTests.sunLitScene()
        scene.camera = OrbitCamera(target: [0, 0, 0], distance: 8, yaw: 0, pitch: 8, fieldOfView: 50)
        scene.lighting.skyBrightness = 0
        scene.lighting.sunBrightness = 0
        scene.lighting.haloStrength = 0
        scene.lighting.fog = Fog(isShown: true, distance: 10, hug: 0, scatter: 1.0, anisotropy: 0.2)

        // Local bulb floating beside the box in view of an open-sky ray.
        scene.lighting.lights = [
            Light(kind: .local, azimuth: -35, elevation: 15, brightness: 6, colour: [1, 0.8, 0.5],
                  falloff: 1, localDistance: 3.0, localRadius: 0.2),
        ]
        let openSkyPixel = 15 * GroundTests.width + 12
        let withLocal = GroundTests.averages(scene, ground: nil, samples: 64)[openSkyPixel]
        #expect(withLocal > 0.02, "local bulb should illuminate surrounding volumetric fog: \(withLocal)")

        // Headlight pointing forward from the camera into the mist.
        scene.lighting.lights = [
            Light(kind: .headlight, brightness: 4, colour: [0.8, 0.9, 1],
                  beamWidth: 90, beamEdge: 0.4, falloff: 0.5, distanceAhead: 0.0),
        ]
        let withHeadlight = GroundTests.averages(scene, ground: nil, samples: 64)[openSkyPixel]
        #expect(withHeadlight > 0.02, "headlight should scatter visibly in volumetric fog: \(withHeadlight)")
    }

    /// The haze a point light adds keeps the fall-off's old limit, a tenth of the reference
    /// distance, where a surface's is a hundredth (step 78-2): every camera ray starts at a
    /// headlight at the camera, so the limit alone sets how bright that haze is, and at a
    /// hundredth it was about ten times brighter and speckled. Measured against the same
    /// headlight with Fall-off 0, which has no limit to reach.
    @Test func fogNearAPointLightKeepsTheWiderLimit() {
        var scene = GroundTests.sunLitScene()
        scene.camera = OrbitCamera(target: [0, 0, 0], distance: 8, yaw: 0, pitch: 8, fieldOfView: 50)
        scene.lighting.skyBrightness = 0
        scene.lighting.sunBrightness = 0
        scene.lighting.haloStrength = 0
        scene.lighting.fog = Fog(isShown: true, distance: 10, hug: 0, scatter: 1.0, anisotropy: 0.2)
        let openSkyPixel = 15 * GroundTests.width + 12
        func haze(falloff: Double) -> Float {
            scene.lighting.lights = [Light(kind: .headlight, brightness: 1, falloff: falloff)]
            return GroundTests.averages(scene, ground: nil, samples: 256)[openSkyPixel]
        }
        let even = haze(falloff: 0), lamp = haze(falloff: 1)
        #expect(even > 0.01, "the headlight lights the fog: \(even)")
        // About 18 at a tenth (twice the orbit distance over the limit, against the fog's own
        // depth); about ten times that at a hundredth.
        #expect(lamp > 9 * even && lamp < 40 * even, "the lamp's haze is \(lamp / even) times the even light's")
    }
}

/// `fogClearance()` (Fog.h) on its own, against the integral added up in small steps.
@Suite(.tags(.gpu))
nonisolated struct FogClearanceTests {
    nonisolated struct Case: CustomTestStringConvertible {
        let name: String
        let hug: Double
        /// Density at the ground's height, per unit length.
        let density: Double
        /// Heights over the ground's height of the ray's two ends, and how far apart they are sideways.
        let from: Double, to: Double, sideways: Double
        var testDescription: String { name }
    }

    /// Each exponent is hug × height: past 60 it is over the shader's cap.
    nonisolated static let cases = [
        Case(name: "far above, down to the ground", hug: 4, density: 1, from: 18, to: 0, sideways: 24),
        Case(name: "further above, down to the ground", hug: 10, density: 1, from: 80, to: 0, sideways: 5),
        Case(name: "far above, stopping over the fog", hug: 4, density: 1, from: 18, to: 1, sideways: 24),
        Case(name: "from the ground up", hug: 4, density: 1, from: 0, to: 18, sideways: 24),
        Case(name: "a little way down", hug: 0.3, density: 0.05, from: 4, to: 0, sideways: 9),
        Case(name: "far below, looking down", hug: 10, density: 1, from: -6.5, to: -13, sideways: 2),
        Case(name: "far below, looking up", hug: 10, density: 1, from: -13, to: -6.5, sideways: 2),
        Case(name: "level, in the fog", hug: 4, density: 0.05, from: 0.2, to: 0.2, sideways: 20),
        Case(name: "almost level", hug: 1, density: 0.05, from: 0.2, to: 0.1999, sideways: 20),
        Case(name: "even fog", hug: 0, density: 0.05, from: 18, to: 0, sideways: 24),
        Case(name: "dense uniform fog past cap", hug: 0, density: 6.9, from: 0, to: 0, sideways: 100),
    ]

    /// Fog hugging the ground must not vanish for a camera high above it, nor overflow for one far below.
    @Test(arguments: cases)
    func matchesTheIntegralAtAnyHeight(_ test: Case) throws {
        let groundHeight = -1.5
        let fog = Fog(isShown: true, distance: log(2) / test.density, hug: test.hug)
        let start = SIMD3(0, groundHeight + test.from, 0)
        let end = SIMD3(test.sideways, groundHeight + test.to, 0)
        let expected = FogRenderTests.clearance(fog, groundHeight: groundHeight, from: start, to: end)

        let gpu = try TestGPU()
        let direction = simd_normalize(end - start)
        let ray = [SIMD4<Float>(SIMD3<Float>(start), 0),
                   SIMD4<Float>(SIMD3<Float>(direction), Float(simd_length(end - start)))]
        let clearance = Double(try gpu.run(try gpu.kernel("fogClearanceCheck"),
                                           [.value(FogUniforms(fog, groundHeight: groundHeight, cameraDistance: 1)), .list(ray)], width: 1, as: Float.self)[0])
        #expect(clearance.isFinite && abs(clearance - expected) < 1e-3, "got \(clearance), the integral gives \(expected)")
    }

    /// `sampleFogDistance()` inverts `fogOpticalDepth()` accurately at every height, including
    /// extreme ground-hugging cases where naive `exp(atOrigin)` would overflow or underflow.
    @Test(arguments: cases)
    func sampleDistanceInvertsOpticalDepth(_ test: Case) throws {
        let groundHeight = -1.5
        let fog = Fog(isShown: true, distance: log(2) / test.density, hug: test.hug, scatter: 0.75)
        let start = SIMD3(0, groundHeight + test.from, 0)
        let end = SIMD3(test.sideways, groundHeight + test.to, 0)
        let tMax = Float(simd_length(end - start))

        let gpu = try TestGPU()
        let kernel = try gpu.kernel("fogSampleCheck")
        let direction = simd_normalize(end - start)
        let ray = [SIMD4<Float>(SIMD3<Float>(start), 0),
                   SIMD4<Float>(SIMD3<Float>(direction), tMax)]

        for u: Float in [0.15, 0.5, 0.85] {
            let res = try gpu.run(kernel, [.value(FogUniforms(fog, groundHeight: groundHeight, cameraDistance: 1)), .list(ray), .value(u)],
                                  width: 1, as: SIMD4<Float>.self)[0]
            let (tScatter, weight, tauAt, tauMax) = (res.x, res.y, res.z, res.w)
            let oneMinusT = 1.0 - exp(-tauMax)
            // Every case's fog is thick enough along its ray to scatter some light: a depth of
            // 0, or one that is not a number, is a fault and not a case to pass over.
            #expect(tauMax.isFinite, "the optical depth is not a number")
            try #require(oneMinusT > 1e-6, "no fog along the ray (optical depth \(tauMax))")
            #expect(tScatter.isFinite && tScatter >= 0 && tScatter <= tMax + 1e-4,
                    "tScatter \(tScatter) out of [0, \(tMax)] for u=\(u)")
            #expect(abs(weight - Float(fog.scatter) * oneMinusT) < 1e-4,
                    "weight \(weight) vs expected \(Float(fog.scatter) * oneMinusT)")
            let expectedTau = min(-log(max(1.0 - u * oneMinusT, 1e-20)), tauMax)
            // Even when tauMax hits the 60.0 cap, u in [0.15, 0.85] samples expectedTau < 2.0,
            // so tScatter must sit where fogOpticalDepth(tScatter) == expectedTau. The one
            // exception is a ray that starts so deep under the fog's ground that the density
            // there is over the shader's cap (an exponent past 60): the distance is then too
            // short for a float to place. Decided from the case, never from the answer: a zero
            // distance in fog that is merely thick used to excuse itself (outside review #36).
            let startsPastTheCap = -test.hug * test.from >= 60
            if !startsPastTheCap {
                #expect(abs(tauAt - expectedTau) < max(0.02, 0.02 * expectedTau),
                        "tauAt \(tauAt) vs expectedTau \(expectedTau) (tauMax \(tauMax), tScatter \(tScatter), u \(u))")
            } else {
                #expect(tauAt.isFinite && tauAt >= 0 && tauAt <= 60.0)
                // Too short to place, but short it must be: a long one was caught before too.
                #expect(tScatter <= 1e-4, "tScatter \(tScatter) in fog past the cap (u \(u))")
            }
        }
    }
}

extension FogClearanceTests {
    /// `sampleCameraFogDistance()` (step 87) draws the scatter point from the stretch that has
    /// fog, [start, tMax]: never nearer than the start, weighted by that stretch's fog alone,
    /// and placed where the depth counted from the start is the one asked for.
    /// The cases whose far end is down in the fog, so there is fog past the start, and whose
    /// near end is not under the density's cap (`sampleDistanceInvertsOpticalDepth`).
    @Test(arguments: cases.filter { $0.hug * $0.to <= 1 && -$0.hug * $0.from < 60 })
    func aStartedFogScattersOnlyPastItsStart(_ test: Case) throws {
        let groundHeight = -1.5
        let origin = SIMD3(0, groundHeight + test.from, 0)
        let end = SIMD3(test.sideways, groundHeight + test.to, 0)
        let tMax = Float(simd_length(end - origin))
        // Camera distance 1, so the start is in world units: 0.4 of the way along.
        let fog = Fog(isShown: true, distance: log(2) / test.density, hug: test.hug, scatter: 0.75,
                      start: Double(0.4 * tMax))
        let uniforms = FogUniforms(fog, groundHeight: groundHeight, cameraDistance: 1)

        let gpu = try TestGPU()
        let kernel = try gpu.kernel("cameraFogSampleCheck")
        let ray = [SIMD4<Float>(SIMD3<Float>(origin), 0),
                   SIMD4<Float>(SIMD3<Float>(simd_normalize(end - origin)), tMax)]
        for u: Float in [0.15, 0.5, 0.85] {
            let res = try gpu.run(kernel, [.value(uniforms), .list(ray), .value(u)], width: 1, as: SIMD4<Float>.self)[0]
            let (tScatter, weight, tauAt, tauMax) = (res.x, res.y, res.z, res.w)
            #expect(tauMax.isFinite && tauAt.isFinite && weight.isFinite, "not a number")
            let oneMinusT = 1 - exp(-tauMax)
            try #require(oneMinusT > 1e-6, "no fog past the start (optical depth \(tauMax))")
            #expect(tScatter >= uniforms.start - 1e-4 && tScatter <= tMax + 1e-4,
                    "tScatter \(tScatter) out of [\(uniforms.start), \(tMax)] for u=\(u)")
            #expect(abs(weight - Float(fog.scatter) * oneMinusT) < 1e-4, "weight \(weight)")
            let expectedTau = min(-log(max(1 - u * oneMinusT, 1e-20)), tauMax)
            #expect(abs(tauAt - expectedTau) < max(0.02, 0.02 * expectedTau),
                    "depth \(tauAt) from the start to the scatter point, asked for \(expectedTau) (u \(u))")
        }

        // A ray that ends before the fog starts scatters nothing.
        var short = ray
        short[1].w = 0.3 * tMax
        let none = try gpu.run(kernel, [.value(uniforms), .list(short), .value(Float(0.5))], width: 1, as: SIMD4<Float>.self)[0]
        #expect(none.y == 0, "a ray that stops short of the start got weight \(none.y)")
    }
}

/// Showing fog is one undo step and makes a half-thinned fog whole.
@Suite(.tags(.model))
@MainActor
struct FogUndoTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    @Test func showFogIsOneStep() {
        state.setFogShown(true)
        #expect(state.scene.lighting.fog.isShown)
        state.set(\.lighting.fog.distance, to: 25, actionName: "Change Fog Distance")
        undoManager.undo()
        #expect(state.scene.lighting.fog == Fog(isShown: true))
        undoManager.undo()
        #expect(state.scene.lighting.fog == Fog())
    }

    @Test func showingAgainMakesAThinnedFogWhole() {
        state.set(\.lighting.fog, to: Fog(isShown: true, amount: 0.4), actionName: "Keep Mix")
        state.setFogShown(false)
        state.setFogShown(true)
        #expect(state.scene.lighting.fog.amount == 1 && state.scene.lighting.fog.isShown)
    }

    /// Scale with camera (step 88) rewrites Distance and Hug ground for the camera as it
    /// stands, so the renderer's fog is unchanged, and is one undo step.
    @Test func scalingWithTheCameraKeepsThePictureAndIsOneStep() {
        let world = Fog(isShown: true, distance: 2, hug: 1.5)
        state.set(\.lighting.fog, to: world, actionName: "Change Fog")
        let before = LightingUniforms(state.scene).fog
        state.setFogScalesWithCamera(true)
        let fog = state.scene.lighting.fog
        #expect(fog.scalesWithCamera && fog.distance != world.distance, "the default camera is not 1 away")
        let after = LightingUniforms(state.scene).fog
        #expect(abs(after.density / before.density - 1) < 1e-6 && abs(after.falloff / before.falloff - 1) < 1e-6)
        undoManager.undo()
        #expect(state.scene.lighting.fog == world)
    }
}
