import Foundation
import Metal
import Testing
@testable import Foldscape

/// The denoiser does its job: one denoised sample is much closer to a clean render than one raw
/// sample. No stored image: MetalFX is Apple's code and may change with macOS, so the test
/// compares against the path tracer's own clean render with a generous margin. The furnace and
/// reference-image tests keep checking the raw path tracer.
@MainActor
struct DenoiserTests {
    static let renderer = ReferenceImageTests.renderer
    static let scene = ReferenceImageTests.scene
    static let width = ReferenceImageTests.width
    static let height = ReferenceImageTests.height

    /// One sample, denoised at full size, presented as the window would show it.
    static func denoisedOneSample() -> MTLTexture {
        guard let denoiser = Denoiser(device: renderer.device, commandQueue: renderer.commandQueue,
                                      inputWidth: width, inputHeight: height, outputWidth: width, outputHeight: height),
              let commandBuffer = renderer.commandQueue.makeCommandBuffer()
        else { fatalError("No denoiser on this GPU") }
        let accumulation = renderer.makeAccumulation(width: width, height: height)
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: Renderer.pixelFormat, width: width, height: height, mipmapped: false)
        descriptor.usage = [.shaderWrite]
        descriptor.storageMode = .shared
        let output = renderer.device.makeTexture(descriptor: descriptor)!
        renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: scene, debugView: .shaded,
                              guides: denoiser.guides)
        denoiser.encode(colour: accumulation, sampleCount: 1, camera: scene.camera, jitter: SIMD2(0.5, 0.5),
                        resetHistory: true, exposureScale: Float(scene.post.exposureScale), on: commandBuffer)
        renderer.encodePresent(from: accumulation, sampleCount: 1, into: output, on: commandBuffer,
                               debugView: .shaded, post: scene.post, denoised: denoiser.output)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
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
    @Test func denoisingOneSampleBeatsRaw() {
        let clean = PixelImage(texture: Self.renderer.renderOffscreen(
            width: Self.width, height: Self.height, samples: 256, scene: Self.scene, debugView: .shaded))
        let raw = PixelImage(texture: Self.renderer.renderOffscreen(
            width: Self.width, height: Self.height, samples: 1, scene: Self.scene, debugView: .shaded))
        let denoised = PixelImage(texture: Self.denoisedOneSample())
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
}
