import Foundation
import Metal
import Testing
@testable import Foldscape

/// A surface with a shine (step 30a, Shaders/Gloss.h), checked on the GPU without a picture.
/// Gloss.h has two halves that must describe the same surface: what a bounce carries on
/// (`glossBounce`) and what a light adds (`reflected`). A slip in either (a missing π, a wrong
/// shadowing term) would make highlights too bright or too dim with nothing on screen saying so.
@Suite(.tags(.gpu))
struct GlossTests {
    struct Case {
        var roughness: Float, metal: Float, cosine: Float; var grey: Float = 1
        /// A clear coat over it (step 32); 0 is none.
        var coat: Float = 0, coatRoughness: Float = 0
    }
    struct Measured { var byBouncing: Float, byLights: Float, largestWeight: Float }

    static let cases: [Case] = [0.5, 0.75, 1].flatMap { roughness in
        [0, 0.5, 1].flatMap { metal in
            [0.2, 0.6, 1].map { Case(roughness: Float(roughness), metal: Float(metal), cosine: Float($0)) }
        }
    }

    /// A white surface never multiplies a path's light by more than 1, whatever the sliders say:
    /// no light is created, sample by sample.
    @Test func aWhiteSurfaceNeverCarriesOnMoreThanItReceived() throws {
        let measured = try Self.measure(Self.cases + [Case(roughness: 0, metal: 1, cosine: 0.5),
                                                      Case(roughness: 0, metal: 0, cosine: 0.05)])
        let over = measured.filter { $0.largestWeight > 1.0001 }
        #expect(over.isEmpty, "weights above 1: \(over)")
    }

    /// Lights and bounces agree: a white sky reaches the viewer in the same amount whether it is
    /// found by bouncing or summed as a light from every direction.
    @Test func lightsAndBouncesDescribeTheSameSurface() throws {
        let measured = try Self.measure(Self.cases)
        let apart = zip(Self.cases, measured).filter { abs($0.1.byBouncing - $0.1.byLights) > 0.01 }
        #expect(apart.isEmpty, "bounce and light disagree: \(apart)")
    }

    /// White stays white: what the shine doesn't mirror comes out of the matte layer, and what
    /// is caught between the facets of a rough surface is sent on, not dropped. So Roughness
    /// and Metal change how a white surface reflects, never how much.
    @Test func aWhiteSurfaceCarriesOnAllItReceived() throws {
        let cases = Self.cases + [Case(roughness: 0, metal: 1, cosine: 0.5), Case(roughness: 0.2, metal: 0, cosine: 0.1)]
        let measured = try Self.measure(cases)
        let dim = zip(cases, measured).filter { abs($0.1.byBouncing - 1) > 0.001 }
        #expect(dim.isEmpty, "not all the light: \(dim)")
    }

    /// A rough grey metal reflects what light bouncing between its facets really leaves, not
    /// more. Reference values: a full simulation of those bounces for a metal reflecting 0.4
    /// head on (docs/research/rough-metal-energy.md, section 4; computed there, not taken from a
    /// paper, so the margins are wide: 0.02). Tinting the caught light just once more, as step
    /// 30a first did, gave 0.234 in the first case; dropping it, 0.123.
    @Test func aRoughGreyMetalIsAsDarkAsItShouldBe() throws {
        let cases = [Case(roughness: 1, metal: 1, cosine: 1, grey: 0.4), Case(roughness: 1, metal: 1, cosine: 0.5, grey: 0.4),
                     Case(roughness: 1, metal: 1, cosine: 0.1, grey: 0.4), Case(roughness: 0.7071, metal: 1, cosine: 1, grey: 0.4)]
        let reference: [Float] = [0.2028, 0.2573, 0.3606, 0.3245]
        let measured = try Self.measure(cases)
        let off = zip(zip(cases, measured), reference).filter { abs($0.0.1.byBouncing - $0.1) > 0.02 || abs($0.0.1.byLights - $0.1) > 0.02 }
        #expect(off.isEmpty, "off the reference: \(off)")
    }

    static let coatedCases: [Case] = [(1, 0), (0.5, 0), (0.6, 1)].flatMap { (roughness: Float, metal: Float) in
        [0.5, 0.8].flatMap { (coatRoughness: Float) in
            [0.2, 0.6, 1].map { Case(roughness: roughness, metal: metal, cosine: $0, coat: 1, coatRoughness: coatRoughness) }
        }
    }

    /// A white surface under a clear coat (step 32) still carries on exactly what it received,
    /// no sample more: the coat's facet takes a share and the surface below gets the rest. And
    /// lights and bounces still agree (compared for coats of Roughness 0.5 and up, as for the
    /// bare shine: a narrower highlight is too noisy to sum this way in a test's time. Run once
    /// with 8 million samples, coats of Roughness 0.2 agreed within 0.008).
    @Test func aCoatSplitsTheLightAndAddsNone() throws {
        let cases = Self.coatedCases + [Case(roughness: 1, metal: 0, cosine: 0.05, coat: 1, coatRoughness: 0),
                                        Case(roughness: 0.5, metal: 0, cosine: 0.2, coat: 1, coatRoughness: 0.2),
                                        Case(roughness: 0.3, metal: 1, cosine: 0.5, coat: 0.5, coatRoughness: 0.8)]
        let measured = try Self.measure(cases, kernel: "coatCheck")
        let over = measured.filter { $0.largestWeight > 1.0001 }
        #expect(over.isEmpty, "weights above 1: \(over)")
        let dim = zip(cases, measured).filter { abs($0.1.byBouncing - 1) > 0.001 }
        #expect(dim.isEmpty, "not all the light: \(dim)")
        let apart = zip(cases, measured).prefix(Self.coatedCases.count).filter { abs($0.1.byBouncing - $0.1.byLights) > 0.01 }
        #expect(apart.isEmpty, "bounce and light disagree: \(apart)")
    }

    /// A mid grey under a full coat comes out darker, as a wet stone does: seen head on, the
    /// coat mirrors 4 % and the grey below, 0.5, shows as 0.5 × 0.4 / (1 − 0.5 × 0.6) = 0.286
    /// (`underCoat()` in Gloss.h). 0.04 + 0.96 × 0.286 = 0.314.
    @Test func aGreyUnderACoatIsDarker() throws {
        let measured = try Self.measure([Case(roughness: 1, metal: 0, cosine: 1, grey: 0.5, coat: 1, coatRoughness: 0.3)],
                                        kernel: "coatCheck")
        #expect(abs(measured[0].byBouncing - 0.314) < 0.005, "\(measured[0])")
        #expect(abs(measured[0].byLights - 0.314) < 0.01, "\(measured[0])")
    }

    static func measure(_ cases: [Case], samples: UInt32 = 1 << 18, kernel: String = "glossCheck") throws -> [Measured] {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let library = try device.makeDefaultLibrary(bundle: Bundle(for: GlossToken.self))
        let queue = try #require(device.makeCommandQueue())
        let pipeline = try device.makeComputePipelineState(function: try #require(library.makeFunction(name: kernel)))
        // glossCheck reads one float4 per case; coatCheck a second one, with the coat.
        var input = cases.flatMap { c in
            [SIMD4<Float>(c.roughness, c.metal, c.cosine, c.grey == 1 ? 0 : c.grey)]
                + (kernel == "coatCheck" ? [SIMD4<Float>(c.coat, c.coatRoughness, 0, 0)] : [])
        }
        var samples = samples
        let output = try #require(device.makeBuffer(length: cases.count * 3 * MemoryLayout<Float>.stride,
                                                     options: .storageModeShared))
        let commandBuffer = try #require(queue.makeCommandBuffer())
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        encoder.setBytes(&input, length: input.count * MemoryLayout<SIMD4<Float>>.stride, index: 0)
        encoder.setBytes(&samples, length: MemoryLayout<UInt32>.stride, index: 1)
        encoder.setBuffer(output, offset: 0, index: 2)
        encoder.dispatchThreads(MTLSize(width: cases.count, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: 1, height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        let values = output.contents().bindMemory(to: Float.self, capacity: cases.count * 3)
        return cases.indices.map { Measured(byBouncing: values[3 * $0], byLights: values[3 * $0 + 1],
                                            largestWeight: values[3 * $0 + 2]) }
    }
}

private final class GlossToken {}

/// The shine in rendered pictures: where the highlight falls, and that no light is created.
@Suite(.tags(.gpu))
@MainActor
struct GlossRenderTests {
    static let width = 160, height = 120

    /// The bare box seen from above, looking at the middle of its top face, with a small sun
    /// placed where that face mirrors it straight to the camera: the same angle up, on the far side.
    static func mirroringTheSun(roughness: Double, metal: Double) -> SceneModel {
        var scene = FurnaceTests.furnace(FurnaceTests.box, albedo: 0.5)
        scene.camera = OrbitCamera(target: [0, 1, 0], distance: 6, yaw: 30, pitch: 35, fieldOfView: 30)
        scene.lighting.skyBrightness = 0
        scene.lighting.sunBrightness = 1
        scene.lighting.sunColour = [1, 1, 1]
        scene.lighting.sunSize = 1
        scene.lighting.sunAzimuth = 30 - 180
        scene.lighting.sunElevation = 35
        scene.lighting.bounces = 1
        scene.material.roughness = roughness
        scene.material.metal = metal
        return scene
    }

    static func brightness(_ scene: SceneModel, samples: Int = 16) -> [Float] {
        FurnaceTests.renderer.renderAccumulation(width: width, height: height, samples: samples, scene: scene,
                                                 debugView: .shaded).averageBrightness(samples: samples)
    }

    /// A polished metal face shows the sun as a highlight where a mirror would show it, the
    /// middle of the picture here, far brighter than a matte face is there.
    @Test func thePolishedFaceMirrorsTheSunWhereAMirrorWould() throws {
        let matte = Self.brightness(Self.mirroringTheSun(roughness: 1, metal: 0))
        let polished = Self.brightness(Self.mirroringTheSun(roughness: 0.2, metal: 1))
        let centre = Self.height / 2 * Self.width + Self.width / 2
        let brightest = try #require(polished.indices.max { polished[$0] < polished[$1] })
        let offCentre = hypot(Double(brightest % Self.width - Self.width / 2), Double(brightest / Self.width - Self.height / 2))
        #expect(offCentre <= 2, "the highlight is \(offCentre) pixels from the middle")
        #expect(polished[centre] > 20 * matte[centre], "highlight \(polished[centre]), matte \(matte[centre])")
    }

    /// A clear coat puts its own sharp highlight over a rough metal's wide one (step 32): the
    /// middle of the picture, where a mirror would show the sun, is far brighter with the coat,
    /// and a little way off, where only the wide highlight reaches, it is not.
    @Test func aCoatAddsASharpHighlightOverAWideOne() throws {
        var coated = Self.mirroringTheSun(roughness: 0.6, metal: 1)
        coated.material.coat = 1
        coated.material.coatRoughness = 0.2
        let bare = Self.brightness(Self.mirroringTheSun(roughness: 0.6, metal: 1)), with = Self.brightness(coated)
        let centre = Self.height / 2 * Self.width + Self.width / 2
        #expect(with[centre] > 2 * bare[centre], "coated \(with[centre]), bare \(bare[centre])")
        let aside = centre + 20
        #expect(with[aside] < 1.2 * bare[aside], "20 pixels aside: coated \(with[aside]), bare \(bare[aside])")
    }

    /// Without a coat, Coat roughness changes nothing: not one bit of the picture.
    @Test func coatRoughnessDoesNothingWithoutACoat() throws {
        var scene = Self.mirroringTheSun(roughness: 0.6, metal: 1)
        let before = Self.brightness(scene)
        scene.material.coatRoughness = 0.9
        #expect(Self.brightness(scene) == before)
    }

    /// A rougher face spreads the same light wider: a dimmer peak, over more pixels.
    @Test func roughnessSpreadsTheHighlight() throws {
        let sharp = Self.brightness(Self.mirroringTheSun(roughness: 0.2, metal: 1))
        let soft = Self.brightness(Self.mirroringTheSun(roughness: 0.4, metal: 1))
        let sharpPeak = try #require(sharp.max()), softPeak = try #require(soft.max())
        let sharpSize = sharp.filter { $0 > sharpPeak / 2 }.count, softSize = soft.filter { $0 > softPeak / 2 }.count
        #expect(softPeak < sharpPeak / 4, "peaks: soft \(softPeak), sharp \(sharpPeak)")
        #expect(softSize > 4 * sharpSize, "pixels above half the peak: soft \(softSize), sharp \(sharpSize)")
    }

    /// No bright speckles round the foot of a shape on a half-shiny ground (step 31b): a
    /// highlight met after a matte bounce is widened (`highlightAlphaAfterMatte` in Gloss.h), so
    /// few pixels of a short render stand far above what they settle to. A speckle is one
    /// sample many times too bright, so it shows as a pixel well above the long render's.
    @Test func aShortRenderOfAShinyGroundHasFewSpeckles() throws {
        // The default shape standing on a brushed metal ground, seen from a little above.
        var scene = SceneModel()
        scene.camera.distance *= 1.5
        scene.camera.pitch = 14
        scene.camera.target = scene.placement.position
        scene.ground = Ground(isShown: true, height: GroundSheets.footprint(of: scene).lowest,
                              colour: [0.8, 0.8, 0.8], roughness: 0.2, metal: 1)
        let short = Self.brightness(scene, samples: 32), long = Self.brightness(scene, samples: 1024)
        let speckled = zip(short, long).filter { $0 > 1.5 * $1 + 0.05 }.count
        let share = Double(speckled) / Double(short.count)
        // Measured: 1 pixel of 19 200 with the widening, 135 without it.
        #expect(share < 0.002, "\(speckled) of \(short.count) pixels are speckles")
    }

    /// A polished metal shape standing on a mirror ground, seen close and low with a low sun, so
    /// much of its detail is finer than a pixel: the view that glittered and settled slowly
    /// before step 31c (a scene the owner saved).
    static func glitteringShape(smoothing: Double) -> SceneModel {
        var scene = SceneModel()
        scene.material.roughness = 0
        scene.material.metal = 1
        scene.material.glitterSmoothing = smoothing
        scene.ground = Ground(isShown: true, height: -1.618, colour: [0.25, 0.25, 0.25], roughness: 0, metal: 1)
        scene.camera = OrbitCamera(target: [-0.598, -1.555, -1.148], distance: 1.889, yaw: -119.9, pitch: 23,
                                   fieldOfView: 42)
        scene.lighting.sunAzimuth = 126.25
        scene.lighting.sunElevation = 19
        scene.lighting.sunSize = 4.58
        return scene
    }

    /// Glitter smoothing (step 31c) calms that view: far fewer pixels of a short render stand
    /// well above what they settle to.
    @Test func glitterSmoothingCalmsAPolishedShape() throws {
        func speckles(smoothing: Double) -> Int {
            let scene = Self.glitteringShape(smoothing: smoothing)
            let short = Self.brightness(scene, samples: 32), long = Self.brightness(scene, samples: 1024)
            return zip(short, long).filter { $0 > 1.5 * $1 + 0.05 }.count
        }
        let without = speckles(smoothing: 0), with = speckles(smoothing: 0.5)
        // Measured: 374 pixels of 19 200 without, 11 with.
        #expect(with * 3 < without, "speckled pixels: \(with) with smoothing, \(without) without")
    }

    /// A flat polished face has no bend within a pixel, so Glitter smoothing leaves its
    /// highlight exactly as sharp and as bright as it was, even at the slider's top.
    @Test func glitterSmoothingLeavesAFlatFaceAlone() throws {
        var scene = Self.mirroringTheSun(roughness: 0.2, metal: 1)
        let plain = Self.brightness(scene)
        scene.material.glitterSmoothing = 1
        let smoothed = Self.brightness(scene)
        let peak = try #require(plain.max())
        // The middle of the picture: the top face round the highlight, away from the box's edges.
        var largest: Float = 0
        for y in Self.height / 2 - 15..<Self.height / 2 + 15 {
            for x in Self.width / 2 - 20..<Self.width / 2 + 20 {
                largest = max(largest, abs(plain[y * Self.width + x] - smoothed[y * Self.width + x]))
            }
        }
        #expect(largest < 0.001 * peak, "largest change \(largest), highlight peak \(peak)")
    }

    /// Just below Roughness 1 the picture is nearly the matte one: no jump when the slider
    /// leaves its matte end (the matte surface has its own code).
    @Test func justBelowMatteLooksNearlyMatte() {
        var scene = SceneModel.reference
        let matte = Self.brightness(scene, samples: 64)
        scene.material.roughness = 0.99
        let nearly = Self.brightness(scene, samples: 64)
        let mean = { (values: [Float]) in values.reduce(0, +) / Float(values.count) }
        #expect(abs(mean(nearly) / mean(matte) - 1) < 0.02, "matte \(mean(matte)), at 0.99 \(mean(nearly))")
    }
}
