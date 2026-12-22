import Foundation
import Metal
import Testing
import simd
@testable import Foldscape

/// Step 25a: fog and the sun's halo as settings of the light: saved, clamped, blended.
@Suite(.tags(.model))
struct FogModelTests {
    static let shown = Fog(isShown: true, distance: 20, hug: 2)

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
            "fog": { "isShown": true, "distance": 0, "hug": 99, "amount": 3 } } } }
        """#
        let lighting = try SceneFile.scene(from: Data(json.utf8)).lighting
        #expect(lighting.haloStrength == 0)
        #expect(lighting.haloSize == Lighting.haloSizeRange.upperBound)
        #expect(lighting.fog == Fog(isShown: true, distance: Fog.distanceRange.lowerBound,
                                    hug: Fog.hugRange.upperBound, amount: 1))
    }

    /// Half dissolved at the far distance: ln 2 / distance × amount.
    @Test func densityHalvesTheLightAtTheDistance() {
        #expect(abs(Self.shown.density * 20 - log(2)) < 1e-12)
        var thin = Self.shown
        thin.amount = 0.25
        #expect(abs(thin.density - Self.shown.density / 4) < 1e-12)
        #expect(Fog().density == 0)
    }

    @Test func twoFogsBlendDistanceOnALogScale() {
        let a = Fog(isShown: true, distance: 10, hug: 0)
        let b = Fog(isShown: true, distance: 40, hug: 4)
        let mix = Fog.blend(a, b, 0.5)
        #expect(abs(mix.distance - 20) < 1e-9)
        #expect(mix.hug == 2)
        #expect(Fog.blend(a, a, 0.3) == a)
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
        let fog = FogUniforms(Self.shown, groundHeight: -1.5)
        #expect(abs(fog.density - Float(log(2.0) / 20)) < 1e-7)
        #expect(fog.falloff == 2 && fog.height == -1.5)
        #expect(FogUniforms(Fog(), groundHeight: 0).density == 0)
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
    static func clearance(_ fog: Fog, groundHeight: Double, from origin: SIMD3<Double>, to point: SIMD3<Double>) -> Double {
        let steps = 10_000
        let length = simd_length(point - origin)
        var depth = 0.0
        for i in 0..<steps {
            let y = origin.y + (point.y - origin.y) * (Double(i) + 0.5) / Double(steps)
            depth += fog.density * exp(-fog.hug * (y - groundHeight)) * length / Double(steps)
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
        let clear = GroundTests.averages(scene, ground: GroundTests.ground(), samples: 128)[pixel]

        scene.lighting.fog = Fog(isShown: true, distance: 12, hug: hug)
        let fogged = GroundTests.averages(scene, ground: GroundTests.ground(), samples: 128)[pixel]
        let c = Self.clearance(scene.lighting.fog, groundHeight: Double(GroundTests.groundHeight),
                               from: scene.camera.position, to: point)
        #expect((0.1...0.9).contains(c), "the test wants a middling fog, got clearance \(c)")
        let expected = Float(Double(clear) * c + (1 - c))
        #expect(abs(fogged - expected) < 0.02, "fogged \(fogged), expected \(expected) (clearance \(c))")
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
}

/// `fogClearance()` (Fog.h) on its own, against the integral added up in small steps.
@Suite(.tags(.gpu))
struct FogClearanceTests {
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
    ]

    /// Fog hugging the ground must not vanish for a camera high above it, nor overflow for one far below.
    @Test(arguments: cases)
    func matchesTheIntegralAtAnyHeight(_ test: Case) throws {
        let groundHeight = -1.5
        let fog = Fog(isShown: true, distance: log(2) / test.density, hug: test.hug)
        let start = SIMD3(0, groundHeight + test.from, 0)
        let end = SIMD3(test.sideways, groundHeight + test.to, 0)
        let expected = FogRenderTests.clearance(fog, groundHeight: groundHeight, from: start, to: end)

        let gpu = try BoundingBallTests.GPU()
        let pipeline = try gpu.device.makeComputePipelineState(
            function: try #require(gpu.library.makeFunction(name: "fogClearanceCheck")))
        let output = try #require(gpu.device.makeBuffer(length: MemoryLayout<Float>.stride, options: .storageModeShared))
        let commandBuffer = try #require(gpu.queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        var uniforms = FogUniforms(fog, groundHeight: groundHeight)
        let direction = simd_normalize(end - start)
        var ray = [SIMD4<Float>(SIMD3<Float>(start), 0),
                   SIMD4<Float>(SIMD3<Float>(direction), Float(simd_length(end - start)))]
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&uniforms, length: MemoryLayout<FogUniforms>.stride, index: 0)
        encoder.setBytes(&ray, length: 2 * MemoryLayout<SIMD4<Float>>.stride, index: 1)
        encoder.setBuffer(output, offset: 0, index: 2)
        encoder.dispatchThreads(MTLSize(width: 1, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: 1, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        #expect(commandBuffer.status == .completed)

        let clearance = Double(output.contents().load(as: Float.self))
        #expect(clearance.isFinite && abs(clearance - expected) < 1e-3, "got \(clearance), the integral gives \(expected)")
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
}
