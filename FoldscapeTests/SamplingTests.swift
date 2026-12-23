import Foundation
import Metal
import Testing
@testable import Foldscape

/// Step 61b: verifies Owen-scrambled Sobol-Burley stratification on the GPU, Russian Roulette
/// unbiasedness on dark multi-bounce fractals, and multi-light linearity under stochastic
/// indirect light selection.
@Suite(.tags(.gpu))
@MainActor
struct SamplingTests {
    static let renderer = ReferenceImageTests.renderer

    private static let sobolPipeline: MTLComputePipelineState? = {
        let device = renderer.device
        guard let library = try? device.makeDefaultLibrary(bundle: Bundle(for: SamplingToken.self)),
              let fn = library.makeFunction(name: "sobolNetCheck") else { return nil }
        return try? device.makeComputePipelineState(function: fn)
    }()

    private static func runSobolCheck(pixel: SIMD2<UInt32>, offset: UInt32, dim: UInt32, count: UInt32) throws -> [SIMD4<Float>] {
        let pipeline = try #require(sobolPipeline)
        var params = SIMD4<UInt32>(pixel.x, pixel.y, offset, dim)
        let buffer = try #require(renderer.device.makeBuffer(length: Int(count) * MemoryLayout<SIMD4<Float>>.stride,
                                                             options: .storageModeShared))
        let cb = try #require(renderer.commandQueue.makeCommandBuffer())
        let enc = try #require(cb.makeComputeCommandEncoder())
        enc.setComputePipelineState(pipeline)
        enc.setBytes(&params, length: MemoryLayout<SIMD4<UInt32>>.stride, index: 0)
        enc.setBuffer(buffer, offset: 0, index: 1)
        enc.dispatchThreads(MTLSize(width: Int(count), height: 1, depth: 1),
                            threadsPerThreadgroup: MTLSize(width: min(Int(count), 64), height: 1, depth: 1))
        enc.endEncoding()
        cb.commit()
        cb.waitUntilCompleted()
        let ptr = buffer.contents().bindMemory(to: SIMD4<Float>.self, capacity: Int(count))
        return Array(UnsafeBufferPointer(start: ptr, count: Int(count)))
    }

    /// Every power-of-2 prefix of `RandomStream.sample2D` forms an exact (0, 2)-net (one sample
    /// per elementary 2^a × 2^b interval), stays strictly in [0, 1)^2, maps inside the unit disc,
    /// holds across 65536-aligned video offsets, and decorrelates distinct pixels and dimensions.
    @Test func sobol2DFormsAnExactStratifiedNet() throws {
        let count: UInt32 = 64
        let configs: [(SIMD2<UInt32>, UInt32, UInt32)] = [
            (SIMD2(17, 42), 0, 0),
            (SIMD2(17, 42), 0, 1),
            (SIMD2(18, 42), 0, 0),
            (SIMD2(17, 42), 7 * 65536, 5),
        ]
        var outputs: [[SIMD4<Float>]] = []
        for (pixel, offset, dim) in configs {
            let pts = try Self.runSobolCheck(pixel: pixel, offset: offset, dim: dim, count: count)
            outputs.append(pts)
            var badBounds = 0
            var badDisc = 0
            for p in pts {
                if !(p.x >= 0 && p.x < 1 && p.y >= 0 && p.y < 1) { badBounds += 1 }
                if !(p.z * p.z + p.w * p.w <= 1.0002) { badDisc += 1 }
            }
            #expect(badBounds == 0, "\(badBounds) samples out of [0, 1)^2 for \(pixel), offset \(offset), dim \(dim)")
            #expect(badDisc == 0, "\(badDisc) concentricDisc points outside unit disc")

            // Check exact (0, 2)-net stratification for N = 16 and N = 64 across all elementary splits.
            for (n, m) in [(16, 4), (64, 6)] {
                let prefix = pts.prefix(n)
                for a in 0...m {
                    let b = m - a
                    let nx = 1 << a, ny = 1 << b
                    var bins = Set<Int>()
                    for p in prefix {
                        let ix = min(Int(p.x * Float(nx)), nx - 1)
                        let iy = min(Int(p.y * Float(ny)), ny - 1)
                        bins.insert(iy * nx + ix)
                    }
                    #expect(bins.count == n, "failed (0,2)-net for N=\(n) (\(nx)×\(ny)): \(bins.count) unique bins")
                }
            }
        }
        // Distinct dimensions, pixels, and video offsets must not produce identical sequences.
        #expect(outputs[0] != outputs[1], "distinct dimensions collided")
        #expect(outputs[0] != outputs[2], "adjacent pixels collided")
        #expect(outputs[0] != outputs[3], "video offset collided")
    }

    /// Russian Roulette unbiasedness on bounce 3 (`pathDepth >= 3`): on a uniform matte fractal
    /// of albedo `a` under a unit white sky, the exact contribution of bounce 3 is
    /// `L_4(a) − L_3(a) = a³ · (L_4(1) − L_3(1))`, where `a = 1` bypasses Russian Roulette
    /// completely. Checks both unclamped (`a = 0.5`, `survive = 0.125`) and floor-clamped
    /// (`a = 0.3`, `survive = 0.05`) regimes plus energy boundedness.
    @Test func russianRouletteKeepsDarkMultiBounceUnbiasedAndBounded() {
        let width = 80, height = 60, samples = 256
        // Close-up on the default Fractal Dodecahedron's deep cavities so a substantial share of
        // paths bounce 3+ times before escaping to the uniform white sky.
        func meanBrightness(albedo: Double, bounces: Int) -> (mean: Double, min: Float, max: Float, allFinite: Bool) {
            var scene = FurnaceTests.furnace(Fractal(), albedo: albedo)
            scene.camera.distance = 3.2
            scene.lighting.bounces = bounces
            let values = Self.renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                          scene: scene, debugView: .shaded)
                .averageBrightness(samples: samples)
            let mean = values.reduce(0.0) { $0 + Double($1) } / Double(values.count)
            return (mean, values.min() ?? .nan, values.max() ?? .nan, values.allSatisfy(\.isFinite))
        }

        // White (a = 1): Russian Roulette never triggers, giving the exact bounce-3 escape share.
        let white3 = meanBrightness(albedo: 1.0, bounces: 3)
        let white4 = meanBrightness(albedo: 1.0, bounces: 4)
        let bounce3Share = white4.mean - white3.mean
        #expect(bounce3Share > 0.005, "reference fractal should have measurable bounce-3 energy: \(bounce3Share)")

        for albedo in [0.5, 0.3] {
            let b3 = meanBrightness(albedo: albedo, bounces: 3)
            let b4 = meanBrightness(albedo: albedo, bounces: 4)
            #expect(b4.allFinite && b4.min >= 0 && b4.max <= 1.0001,
                    "albedo \(albedo) out of bounds: min \(b4.min), max \(b4.max)")
            let actualDelta = b4.mean - b3.mean
            let expectedDelta = pow(albedo, 3) * bounce3Share
            let relErr = abs(actualDelta - expectedDelta) / max(expectedDelta, 1e-6)
            #expect(relErr < 0.15,
                    "albedo \(albedo) bounce-3 delta \(actualDelta) drifted from exact a³·share \(expectedDelta) (err \(relErr * 100)%)")
        }
    }

    /// Linearity of light transport: a 4-light, 4-bounce scene (sun + directional + narrow-beam
    /// point headlight + carried finite-bulb headlight, mixed matte/glossy, sky off) using
    /// stochastic indirect light selection from bounce 2 onward must converge to the exact sum
    /// of rendering each light alone, exercising directional, point-beam, and finite-bulb culling.
    @Test func stochasticIndirectLightsMatchSumOfIndividualLights() {
        let width = 80, height = 60, samples = 256
        var base = SceneModel()
        base.lighting.skyBrightness = 0
        base.lighting.bounces = 4
        base.lighting.sunBrightness = 2.4
        base.lighting.sunColour = [1.0, 0.85, 0.70]
        base.lighting.sunAzimuth = 45
        base.lighting.sunElevation = 35
        base.lighting.sunSize = 6
        base.material.roughness = 0.55

        let extras: [Light] = [
            Light(kind: .directional, azimuth: -120, elevation: 20, size: 12, brightness: 1.5, colour: [0.5, 0.75, 1.0]),
            // Point headlight (bulbRadius == 0) with a narrow beam to exercise point & beam culling.
            Light(kind: .headlight, brightness: 1.2, colour: [0.95, 0.55, 0.90], beamWidth: 45, beamEdge: 0.3, falloff: 0.5, distanceAhead: 0),
            // Carried finite-bulb headlight (bulbRadius > 0) with a mid beam to exercise bulb culling & floor.
            Light(kind: .headlight, size: 24, brightness: 0.8, colour: [0.8, 1.0, 0.8], beamWidth: 90, beamEdge: 0.4, falloff: 0.4, distanceAhead: 0.25),
        ]

        var combinedScene = base
        combinedScene.lighting.lights = extras
        let combined = Self.renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                        scene: combinedScene, debugView: .shaded).rgbaFloats()

        // Sum of four independent single-light renders (no stochastic light selection).
        var sum = [Float](repeating: 0, count: combined.count)
        var sunOnly = base
        sunOnly.lighting.lights = []
        let sunPixels = Self.renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                         scene: sunOnly, debugView: .shaded).rgbaFloats()
        for i in sum.indices { sum[i] += sunPixels[i] }

        for extra in extras {
            var single = base
            single.lighting.sunBrightness = 0
            single.lighting.lights = [extra]
            let pixels = Self.renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                          scene: single, debugView: .shaded).rgbaFloats()
            for i in sum.indices { sum[i] += pixels[i] }
        }

        let invSamples = 1.0 / Float(samples)
        var signedDiff = 0.0
        var absDiff = 0.0
        var refEnergy = 0.0
        var channelCount = 0
        var nonFinite = 0
        for p in 0..<(width * height) {
            let baseIdx = p * 4
            for c in 0..<3 {
                let a = Double(combined[baseIdx + c] * invSamples)
                let b = Double(sum[baseIdx + c] * invSamples)
                if !(a.isFinite && a >= 0) { nonFinite += 1 }
                signedDiff += (a - b)
                absDiff += abs(a - b)
                refEnergy += b
                channelCount += 1
            }
        }
        #expect(nonFinite == 0, "\(nonFinite) non-finite or negative channels")
        let meanRef = refEnergy / Double(channelCount)
        let relSignedBias = abs(signedDiff / Double(channelCount)) / max(meanRef, 1e-6)
        let relAbsDiff = (absDiff / Double(channelCount)) / max(meanRef, 1e-6)
        #expect(meanRef > 0.05, "scene was unexpectedly dark: meanRef \(meanRef)")
        #expect(relSignedBias < 0.005, "stochastic light selection showed \(relSignedBias * 100)% signed bias")
        #expect(relAbsDiff < 0.02, "stochastic light selection differed by \(relAbsDiff * 100)% mean abs")
    }

    /// Linearity of light transport for free-standing local bulbs (point `localRadius == 0` and
    /// finite-radius `localRadius > 0`) alongside sun and directional lights from bounce 2 onward,
    /// guarding `extraLightWeight()` culling and `evaluateLight()` for `LightKindLocal`.
    @Test func stochasticIndirectLocalLightsMatchSumOfIndividualLights() {
        let width = 80, height = 60, samples = 256
        var base = SceneModel()
        base.lighting.skyBrightness = 0
        base.lighting.bounces = 4
        base.lighting.sunBrightness = 1.6
        base.lighting.sunColour = [1.0, 0.90, 0.78]
        base.material.roughness = 0.55

        let extras: [Light] = [
            Light(kind: .local, azimuth: 35, elevation: 18, brightness: 2.2, colour: [1.0, 0.65, 0.35],
                  falloff: 1.0, localDistance: 2.8, localRadius: 0),
            Light(kind: .local, azimuth: -130, elevation: 25, brightness: 1.8, colour: [0.45, 0.80, 1.0],
                  falloff: 0.7, localDistance: 3.4, localRadius: 0.45),
            Light(kind: .directional, azimuth: 150, elevation: -15, size: 10, brightness: 1.0, colour: [0.85, 0.75, 1.0]),
        ]

        var combinedScene = base
        combinedScene.lighting.lights = extras
        let combined = Self.renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                        scene: combinedScene, debugView: .shaded).rgbaFloats()

        var sum = [Float](repeating: 0, count: combined.count)
        var sunOnly = base
        sunOnly.lighting.lights = []
        let sunPixels = Self.renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                         scene: sunOnly, debugView: .shaded).rgbaFloats()
        for i in sum.indices { sum[i] += sunPixels[i] }

        for extra in extras {
            var single = base
            single.lighting.sunBrightness = 0
            single.lighting.lights = [extra]
            let pixels = Self.renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                          scene: single, debugView: .shaded).rgbaFloats()
            for i in sum.indices { sum[i] += pixels[i] }
        }

        let invSamples = 1.0 / Float(samples)
        var signedDiff = 0.0
        var absDiff = 0.0
        var refEnergy = 0.0
        var channelCount = 0
        var nonFinite = 0
        for p in 0..<(width * height) {
            let baseIdx = p * 4
            for c in 0..<3 {
                let a = Double(combined[baseIdx + c] * invSamples)
                let b = Double(sum[baseIdx + c] * invSamples)
                if !(a.isFinite && a >= 0) { nonFinite += 1 }
                signedDiff += (a - b)
                absDiff += abs(a - b)
                refEnergy += b
                channelCount += 1
            }
        }
        #expect(nonFinite == 0, "\(nonFinite) non-finite or negative channels")
        let meanRef = refEnergy / Double(channelCount)
        let relSignedBias = abs(signedDiff / Double(channelCount)) / max(meanRef, 1e-6)
        let relAbsDiff = (absDiff / Double(channelCount)) / max(meanRef, 1e-6)
        #expect(meanRef > 0.05, "scene was unexpectedly dark: meanRef \(meanRef)")
        #expect(relSignedBias < 0.005, "local-light stochastic indirect transport showed \(relSignedBias * 100)% signed bias")
        #expect(relAbsDiff < 0.02, "local-light stochastic indirect transport differed by \(relAbsDiff * 100)% mean abs")
    }
}

private final class SamplingToken {}
