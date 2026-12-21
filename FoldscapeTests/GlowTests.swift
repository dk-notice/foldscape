import Foundation
import Metal
import Testing
@testable import Foldscape

/// Step 25b: glow as a post setting: saved, clamped, blended; only its size reaches the samples.
@Suite(.tags(.model))
struct GlowModelTests {
    static let shown = Glow(isShown: true, strength: 0.5, size: 0.01, colour: [0.2, 0.4, 1])

    @Test func olderFilesHaveNoGlow() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "post": { "exposure": 1 } } }"#
        #expect(try SceneFile.scene(from: Data(json.utf8)).post.glow == Glow())
        #expect(Glow().isShown == false)
    }

    @Test func badValuesAreClampedOnLoad() throws {
        let json = #"""
        { "format": "foldscape-scene", "version": 1, "scene": { "post": {
            "glow": { "isShown": true, "strength": -1, "size": 9, "colour": [2, -1, 0.5] } } } }
        """#
        let glow = try SceneFile.scene(from: Data(json.utf8)).post.glow
        #expect(glow == Glow(isShown: true, strength: 0, size: Glow.sizeRange.upperBound, colour: [1, 0, 0.5]))
    }

    @Test func savedAndLoaded() throws {
        var scene = SceneModel()
        scene.post.glow = Self.shown
        let data = try SceneFile.data(for: scene)
        #expect(try SceneFile.scene(from: data).post.glow == Self.shown)
    }

    /// Both shown: size on a log scale. One end only: its strength fades, nothing else moves.
    @Test func blends() {
        var b = Self.shown
        b.size = 0.04
        b.strength = 1
        let mix = Glow.blend(Self.shown, b, 0.5)
        #expect(abs(mix.size - 0.02) < 1e-12)
        #expect(mix.strength == 0.75)
        let fading = Glow.blend(Self.shown, Glow(), 0.25)
        #expect(fading.isShown && fading.size == 0.01 && fading.strength == 0.375 && fading.colour == Self.shown.colour)
        #expect(Glow.blend(Glow(), Self.shown, 0.25).strength == 0.125)
        #expect(Glow.blend(Glow(), Glow(), 0.5) == Glow())
    }

    /// The window restarts on what the samples depend on: Show glow and its size, not strength
    /// or colour, nor any other post setting.
    @Test func onlyTheSizeReachesTheSamples() {
        var post = Post()
        post.exposure = 3
        #expect(post.forSamples == Post())
        post.glow = Self.shown
        var brighter = post
        brighter.glow.strength = 2
        brighter.glow.colour = [1, 1, 1]
        #expect(brighter.forSamples == post.forSamples)
        var bigger = post
        bigger.glow.size = 0.03
        #expect(bigger.forSamples != post.forSamples)
        #expect(post.forSamples != Post())
        post.glow.strength = 0
        #expect(post.forSamples == Post(), "strength 0 shows nothing, so nothing is gathered")
    }

    /// The window renders with `forSamples` in place of the post, final renders with the post
    /// itself: both must gather the glow at the same size, whatever the defaults.
    @Test func theWindowGathersTheGlowAsAFinalRenderDoes() {
        for strength in [0, 0.001, 1, 10.0] {
            for isShown in [false, true] {
                var post = Post()
                post.glow = Self.shown
                post.glow.strength = strength
                post.glow.isShown = isShown
                #expect(post.forSamples.glow.sampledSize == post.glow.sampledSize)
            }
        }
    }

    @Test func presentUniforms() {
        var post = Post()
        post.glow = Self.shown
        let shown = PresentUniforms(sampleCount: 1, debugView: .shaded, denoisedWeight: 0, denoisedSampleCount: 1,
                                    post: post, headroom: 1, output: .picture, height: 100)
        #expect(shown.glowLight == simd_float3(0.1, 0.2, 0.5))
        post.glow.isShown = false
        let hidden = PresentUniforms(sampleCount: 1, debugView: .shaded, denoisedWeight: 0, denoisedSampleCount: 1,
                                     post: post, headroom: 1, output: .picture, height: 100)
        #expect(hidden.glowLight == .zero)
    }
}

/// Step 25b: the glow in the renderer (`glowAlong` in `Marcher.h`, the accumulation's alpha, the
/// present pass). The bare box of `ExtraLightTests` seen from above in the dark: no sky, no sun,
/// so the glow is the only light.
@Suite(.tags(.gpu))
@MainActor
struct GlowRenderTests {
    static let renderer = ExtraLightTests.renderer
    static let width = 120, height = 90, samples = 16

    static func scene(glow: Glow = Glow(isShown: true, strength: 1, size: 0.02, colour: [1, 0, 0])) -> SceneModel {
        var scene = ExtraLightTests.boxScene()
        scene.camera = OrbitCamera(target: [0, 0, 0], distance: 8, yaw: -30, pitch: 35, fieldOfView: 50)
        scene.post = Post(exposure: 0, toneMap: .none)
        scene.post.glow = glow
        return scene
    }

    /// Red, green, blue, glow per pixel, summed over the samples.
    static func sums(_ scene: SceneModel, debugView: DebugView = .shaded) -> [SIMD4<Float>] {
        let texture = renderer.renderAccumulation(width: width, height: height, samples: samples,
                                                  scene: scene, debugView: debugView)
        let values = texture.rgbaFloats()
        return (0..<width * height).map { SIMD4(values[4 * $0], values[4 * $0 + 1], values[4 * $0 + 2], values[4 * $0 + 3]) }
    }

    /// The light gathered stays the same with and without glow (glow goes into alpha only, not
    /// RGB): none in the far corner, most along the box's outline, little on faces seen head-on.
    /// Checked both bit-for-bit on the same unbeamed march path (proving glow itself never touches
    /// RGB) and on `renderAccumulation` (where glow-off uses the coarse beam prepass while glow-on
    /// integrates empty-space steps from `tEnter`, keeping sky exact and box RGB within sub-pixel
    /// hit-shell noise).
    @Test func glowIsGatheredBesideTheLight() throws {
        var lit = Self.scene()
        lit.lighting.skyBrightness = 1
        var unlit = lit
        unlit.post.glow.isShown = false

        // 1. Exact RGB equality when both run without the beam prepass: glow touches alpha only.
        func unbeamedRGB(_ scene: SceneModel) throws -> [SIMD3<Float>] {
            let acc = Self.renderer.makeAccumulation(width: Self.width, height: Self.height, storageMode: .shared)
            let cb = try #require(Self.renderer.commandQueue.makeCommandBuffer())
            for i in 0..<4 {
                Self.renderer.encodeSample(into: acc, sampleIndex: i, on: cb, scene: scene,
                                           debugView: .shaded, warmSiblings: false, beamDepth: nil)
            }
            cb.commit()
            cb.waitUntilCompleted()
            let v = acc.rgbaFloats()
            return (0..<Self.width * Self.height).map { SIMD3(v[4 * $0], v[4 * $0 + 1], v[4 * $0 + 2]) }
        }
        #expect(try unbeamedRGB(lit) == unbeamedRGB(unlit))

        // 2. Full renderAccumulation path (beamed glow-off vs unbeamed glow-on).
        let with = Self.sums(lit), without = Self.sums(unlit)
        let boxPairs = zip(with, without).filter { $0.0.w / Float(Self.samples) > 1e-3 }
        #expect(!boxPairs.isEmpty)
        let meanBoxDiff = boxPairs.reduce(0.0) { total, pair in
            let d = simd_abs(SIMD3(pair.0.x, pair.0.y, pair.0.z) - SIMD3(pair.1.x, pair.1.y, pair.1.z))
            return total + Double(d.x + d.y + d.z)
        } / Double(boxPairs.count * 3 * Self.samples)
        #expect(meanBoxDiff < 0.005, "box RGB shifted with glow on: mean per-sample diff \(meanBoxDiff)")
        #expect(without.allSatisfy { $0.w == 0 })

        let glow = with.map { $0.w / Float(Self.samples) }
        #expect(glow[0] < 1e-3, "far corner glows: \(glow[0])")
        let centre = glow[Self.height / 2 * Self.width + Self.width / 2]  // the top face, head-on
        let brightest = try #require(glow.max())
        // A plain box has no crevices to run along, so it glows far less than a fractal.
        #expect(brightest > 0.02, "brightest glow \(brightest)")
        #expect(centre < brightest / 5, "face \(centre), brightest \(brightest)")
    }

    /// A bigger glow reaches further: more pixels glow at all.
    @Test func sizeReachesFurther() {
        func glowing(_ size: Double) -> Int {
            Self.sums(Self.scene(glow: Glow(isShown: true, strength: 1, size: size))).filter { $0.w / Float(Self.samples) > 0.01 }.count
        }
        #expect(glowing(0.04) > glowing(0.01) + 50)
    }

    /// A ground above the whole box hides it: no glow through the ground.
    @Test func noGlowThroughTheGround() {
        var scene = Self.scene()
        scene.ground = Ground(isShown: true, height: 1.5)
        #expect(Self.sums(scene).allSatisfy { $0.w == 0 })
    }

    @Test func debugViewsGatherNoGlow() {
        #expect(Self.sums(Self.scene(), debugView: .normals).allSatisfy { $0.w == 0 })
    }

    /// In the picture, the glow is its colour × strength × the gathered glow: red alone in the
    /// dark, nothing at strength 0, and the same samples whatever the strength.
    @Test func presentAddsTheGlowsColour() {
        func picture(strength: Double) -> PixelImage {
            var scene = Self.scene()
            scene.post.glow.strength = strength
            return PixelImage(texture: Self.renderer.renderOffscreen(width: Self.width, height: Self.height,
                                                                     samples: Self.samples, scene: scene, debugView: .shaded))
        }
        var off = Self.scene()
        off.post.glow.isShown = false
        let dark = PixelImage(texture: Self.renderer.renderOffscreen(width: Self.width, height: Self.height,
                                                                     samples: Self.samples, scene: off, debugView: .shaded))
        #expect(dark.bytes.enumerated().allSatisfy { $0.offset % 4 == 3 || $0.element == 0 }, "the scene should be black")
        // Strength 0 is still "shown" for the samples, but adds nothing.
        #expect(picture(strength: 0).bytes == dark.bytes)
        let glowing = picture(strength: 10)
        let pixels = (0..<Self.width * Self.height).map { i in (b: glowing.bytes[4 * i], g: glowing.bytes[4 * i + 1], r: glowing.bytes[4 * i + 2]) }
        #expect(pixels.contains { $0.r > 100 })
        #expect(pixels.allSatisfy { $0.g == 0 && $0.b == 0 })
    }

    /// Compensating for a preview frame's sub-pixel jitter shifts the sampled glow back onto the
    /// unjittered image rather than letting it jump with each Halton frame.
    @Test func glowJitterOffsetAlignsJitteredGlow() throws {
        let accWidth = 32, accHeight = 32, outWidth = 64, outHeight = 64
        let accumulation = Self.renderer.makeAccumulation(width: accWidth, height: accHeight, storageMode: .shared)
        // Put a bright vertical glow stripe at column 16.
        var pixels = [SIMD4<Float>](repeating: .zero, count: accWidth * accHeight)
        for y in 0..<accHeight { pixels[y * accWidth + 16] = SIMD4(0, 0, 0, 1) }
        accumulation.replace(region: MTLRegionMake2D(0, 0, accWidth, accHeight), mipmapLevel: 0,
                             withBytes: pixels, bytesPerRow: accWidth * MemoryLayout<SIMD4<Float>>.stride)

        func present(offset: SIMD2<Float>) throws -> PixelImage {
            let output = try #require(Self.renderer.device.makeTexture2D(
                Renderer.pixelFormat, width: outWidth, height: outHeight, usage: .shaderWrite, storageMode: .shared))
            let commandBuffer = try #require(Self.renderer.commandQueue.makeCommandBuffer())
            let post = Post(exposure: 0, toneMap: .none, glow: Glow(isShown: true, strength: 1, size: 0.02, colour: [1, 0, 0]))
            Self.renderer.encodePresent(from: accumulation, sampleCount: 1, into: output, on: commandBuffer,
                                        debugView: .shaded, post: post, glowJitterOffset: offset)
            commandBuffer.commit()
            commandBuffer.waitUntilCompleted()
            return PixelImage(texture: output)
        }
        let unshifted = try present(offset: .zero)
        let shifted = try present(offset: SIMD2(0.5, 0))
        // Shifting by +0.5 accumulation texel (+1 output pixel) moves the stripe's red peak left by 1 pixel.
        func peakX(_ image: PixelImage) -> Int {
            let row = (outHeight / 2) * outWidth
            return (0..<outWidth).max { image.bytes[4 * (row + $0) + 2] < image.bytes[4 * (row + $1) + 2] } ?? 0
        }
        #expect(peakX(shifted) == peakX(unshifted) - 1, "unshifted \(peakX(unshifted)), shifted \(peakX(shifted))")
    }
}
