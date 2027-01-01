import Foundation
import Metal
import Testing
@testable import Foldscape

/// The denoiser does its job: one denoised sample is much closer to a clean render than one raw
/// sample. No stored image: MetalFX is Apple's code and may change with macOS, so the test
/// compares against the path tracer's own clean render with a generous margin. The furnace and
/// reference-image tests keep checking the raw path tracer.
@Suite(.tags(.gpu))
@MainActor
struct DenoiserTests {
    static let renderer = ReferenceImageTests.renderer
    static let scene = ReferenceImageTests.scene
    static let width = ReferenceImageTests.width
    static let height = ReferenceImageTests.height

    /// One sample, denoised at full size, presented as the window would show it.
    static func denoisedOneSample() throws -> MTLTexture {
        let denoiser = try #require(Denoiser(device: renderer.device, inputWidth: width, inputHeight: height,
                                             outputWidth: width, outputHeight: height))
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        let accumulation = renderer.makeAccumulation(width: width, height: height)
        let output = try #require(renderer.device.makeTexture2D(Renderer.pixelFormat, width: width, height: height,
            usage: .shaderWrite, storageMode: .shared))
        renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene, debugView: .shaded,
                              guides: denoiser.guides)
        denoiser.encode(colour: accumulation, sampleCount: 1, camera: scene.camera, jitter: SIMD2(0.5, 0.5),
                        resetHistory: true, exposureScale: Float(scene.post.exposureScale), on: commandBuffer)
        renderer.encodePresent(from: accumulation, sampleCount: 1, into: output, on: commandBuffer,
                               debugView: .shaded, post: scene.post, denoised: denoiser.output)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        #expect(commandBuffer.status == .completed, "the GPU job failed: \(String(describing: commandBuffer.error))")
        return output
    }

    /// Root-mean-square difference per colour channel, in 8-bit steps.
    static func difference(_ a: PixelImage, _ b: PixelImage) -> Double {
        var sum = 0.0, count = 0
        for i in a.bytes.indices where i % 4 != 3 {  // skip alpha
            let d = Double(a.bytes[i]) - Double(b.bytes[i])
            sum += d * d
            count += 1
        }
        return (sum / Double(count)).squareRoot()
    }

    /// Measured: 6.2 vs 10.2 at this size (step 6; docs/features/rendering.md); 0.75 leaves room for a macOS update.
    @Test func denoisingOneSampleBeatsRaw() throws {
        let clean = PixelImage(texture: Self.renderer.renderOffscreen(
            width: Self.width, height: Self.height, samples: 256, scene: Self.scene, debugView: .shaded))
        let raw = PixelImage(texture: Self.renderer.renderOffscreen(
            width: Self.width, height: Self.height, samples: 1, scene: Self.scene, debugView: .shaded))
        let denoised = PixelImage(texture: try Self.denoisedOneSample())
        let rawError = Self.difference(raw, clean)
        let denoisedError = Self.difference(denoised, clean)
        #expect(denoisedError < 0.75 * rawError, "denoised \(denoisedError) vs raw \(rawError)")
    }

    /// The still picture starts fully denoised (matching the preview) and is all raw from 128 samples.
    @Test func fadeGoesFromDenoisedToRaw() {
        let weights = (1...256).map { ViewportRenderer.denoisedWeight(samples: $0) }
        #expect(weights.first == 1)
        #expect(weights[127...].allSatisfy { $0 == 0 })
        #expect(zip(weights, weights.dropFirst()).allSatisfy { $0 >= $1 })
    }

    /// Extreme highlight sums above half-float max (65,504) must stay finite through both MetalFX
    /// denoising (rgba16Float output) and OpenEXR scene-light presentation, never producing NaN or +INF.
    @Test func brightHighlightsStayFiniteInDenoiserAndEXR() throws {
        let width = 32, height = 32
        let denoiser = try #require(Denoiser(device: Self.renderer.device, inputWidth: width, inputHeight: height,
                                             outputWidth: width, outputHeight: height))
        let accumulation = Self.renderer.makeAccumulation(width: width, height: height, storageMode: .shared)
        // Simulate 64 accumulated samples of radiance 2,000 (sum 128,000 > half-float max 65,504),
        // plus one pixel at 500,000 per sample.
        var pixels = [SIMD4<Float>](repeating: SIMD4(128_000, 128_000, 128_000, 0), count: width * height)
        pixels[0] = SIMD4(32_000_000, 32_000_000, 32_000_000, 0)
        accumulation.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
                             withBytes: pixels, bytesPerRow: width * MemoryLayout<SIMD4<Float>>.stride)

        let exr = try #require(Self.renderer.device.makeTexture2D(
            .rgba16Float, width: width, height: height, usage: .shaderWrite, storageMode: .shared))
        let sdr = try #require(Self.renderer.device.makeTexture2D(
            Renderer.pixelFormat, width: width, height: height, usage: .shaderWrite, storageMode: .shared))
        let commandBuffer = try #require(Self.renderer.commandQueue.makeCommandBuffer())
        // Write valid guides once before encoding the denoiser.
        let guideSource = Self.renderer.makeAccumulation(width: width, height: height)
        Self.renderer.encodeSample(into: guideSource, sampleIndex: 0, on: commandBuffer, scene: Self.scene,
                                   debugView: .shaded, guides: denoiser.guides)
        denoiser.encode(colour: accumulation, sampleCount: 64, camera: Self.scene.camera, jitter: SIMD2(0.5, 0.5),
                        resetHistory: true, exposureScale: Float(Self.scene.post.exposureScale), on: commandBuffer)
        Self.renderer.encodePresent(from: accumulation, sampleCount: 64, into: exr, on: commandBuffer,
                                    debugView: .shaded, post: Self.scene.post, mode: .sceneLight)
        Self.renderer.encodePresent(from: accumulation, sampleCount: 64, into: sdr, on: commandBuffer,
                                    debugView: .shaded, post: Self.scene.post, denoised: denoiser.output,
                                    denoisedSampleCount: 1, denoisedWeight: 1)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        #expect(commandBuffer.status == .completed, "the GPU job failed: \(String(describing: commandBuffer.error))")

        var exrHalfs = [Float16](repeating: 0, count: width * height * 4)
        exr.getBytes(&exrHalfs, bytesPerRow: width * 8, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        #expect(exrHalfs.allSatisfy { $0.isFinite }, "EXR output contained non-finite half-floats")

        let sdrImage = PixelImage(texture: sdr)
        // Bright highlights — specifically the extreme spike at pixel (0, 0) — must tone-map bright (not black NaN).
        let spikeMaxChannel = max(sdrImage.bytes[0], max(sdrImage.bytes[1], sdrImage.bytes[2]))
        #expect(spikeMaxChannel > 200, "denoised spike pixel (0, 0) turned dark: \(spikeMaxChannel)")
        let brightest = stride(from: 0, to: sdrImage.bytes.count, by: 4).map { sdrImage.bytes[$0] }.max() ?? 0
        #expect(brightest > 200, "denoised bright highlight turned dark: max \(brightest)")
    }
}
