import Metal
import MetalFX

/// Apple's MetalFX denoiser (`MTLFXTemporalDenoisedScaler`, macOS 26): turns a noisy
/// one-sample path-traced frame into a clean one, and can enlarge it at the same time (the
/// quick preview: half size in, full size out).
///
/// What it needs (found by trying, step 6; docs/features/rendering.md): every frame a noisy colour image plus seven
/// guide images, all required, which the main kernel writes from each camera ray's first
/// hit (`GuideImages`, Shaders/Guides.h). It averages over time itself, using the motion
/// image to follow the picture as the camera moves, so each frame's input must be fresh noise
/// (`FrameUniforms.randomOffset`) with one known sub-pixel shift (`jitter`).
///
/// One instance per (input size, output size); making one takes a few hundredths of a second.
final class Denoiser {
    let inputWidth: Int, inputHeight: Int
    let guides: GuideImages
    /// The clean picture, linear light like the input; `Renderer.encodePresent` runs the post stack on it.
    let output: MTLTexture
    /// Finite, averaged copy of the accumulation texture handed to MetalFX so huge sums or
    /// bright specular highlights never overflow its `rgba16Float` output into +INF/NaN.
    private let input: MTLTexture
    private let preparePipeline: MTLComputePipelineState
    private let scaler: any MTLFXTemporalDenoisedScaler
    /// Three 1×1 exposure textures, used in turn, so the CPU never rewrites one a frame still
    /// being drawn is reading: safe for up to three frames in flight (the window keeps one,
    /// `ViewportRenderer.frameInFlight`).
    private let exposures: [MTLTexture]
    private var exposureValues: [Float?]
    private var encodeCount = 0

    static let outputPixelFormat = MTLPixelFormat.rgba16Float

    /// Nil if this GPU or size isn't supported; the window then shows the raw picture.
    init?(device: MTLDevice,
          inputWidth: Int, inputHeight: Int, outputWidth: Int, outputHeight: Int) {
        guard MTLFXTemporalDenoisedScalerDescriptor.supportsDevice(device) else { return nil }
        let descriptor = MTLFXTemporalDenoisedScalerDescriptor()
        descriptor.colorTextureFormat = Renderer.accumulationPixelFormat
        descriptor.depthTextureFormat = GuideImages.depthFormat
        descriptor.motionTextureFormat = GuideImages.motionFormat
        descriptor.normalTextureFormat = GuideImages.normalFormat
        descriptor.diffuseAlbedoTextureFormat = GuideImages.albedoFormat
        descriptor.specularAlbedoTextureFormat = GuideImages.specularAlbedoFormat
        descriptor.roughnessTextureFormat = GuideImages.roughnessFormat
        descriptor.outputTextureFormat = Self.outputPixelFormat
        descriptor.inputWidth = inputWidth
        descriptor.inputHeight = inputHeight
        descriptor.outputWidth = outputWidth
        descriptor.outputHeight = outputHeight
        guard let scaler = descriptor.makeTemporalDenoisedScaler(device: device),
              let guides = GuideImages(device: device, scaler: scaler,
                                       width: inputWidth, height: inputHeight),
              let library = device.makeDefaultLibrary(),
              let prepareFunction = library.makeFunction(name: "prepareDenoiserInput"),
              let preparePipeline = CompileLimit.shared.run({ try? device.makeComputePipelineState(function: prepareFunction) }),
              let input = device.makeTexture2D(Renderer.accumulationPixelFormat, width: inputWidth, height: inputHeight,
                                               usage: scaler.colorTextureUsage.union([.shaderRead, .shaderWrite]))
        else { return nil }

        // The brightness the denoiser should judge the picture at: the post stack's exposure
        // (Present.metal), kept current by `encode`. Apple warns a mismatch causes flicker and ghosting.
        let exposures = (0..<3).compactMap { _ in
            device.makeTexture2D(.r16Float, width: 1, height: 1, usage: .shaderRead, storageMode: .shared)
        }
        // Private: MetalFX requires it.
        guard let output = device.makeTexture2D(Self.outputPixelFormat, width: outputWidth, height: outputHeight,
                                                usage: scaler.outputTextureUsage.union(.shaderRead)),
              exposures.count == 3
        else { return nil }

        self.inputWidth = inputWidth
        self.inputHeight = inputHeight
        self.scaler = scaler
        self.guides = guides
        self.input = input
        self.preparePipeline = preparePipeline
        self.output = output
        self.exposures = exposures
        exposureValues = Array(repeating: nil, count: exposures.count)
    }

    /// Encodes one denoise of `colour` (an accumulation image at the input size, with the guide
    /// images written by the same scene and camera) into `output`.
    /// - `sampleCount`: how many samples `colour` sums. `prepareDenoiserInput` divides by this
    ///   and clamps RGB to finite half-float headroom (`65,000`) before MetalFX (`preExposure = 1`),
    ///   so `output` is already averaged (`denoisedSampleCount = 1`) and never overflows `rgba16Float`.
    /// - `jitter`: where in each pixel the rays went (0…1, the value given to the kernel);
    ///   (0.5, 0.5) for an average of many samples spread over the pixel.
    /// - `resetHistory`: forget earlier frames, whenever they no longer show the same thing.
    /// - `exposureScale`: the post stack's exposure (`Post.exposureScale`), the brightness the
    ///   picture will be shown at. Written into this frame's 1×1 exposure texture when it differs; safe
    ///   because each texture is reused only three frames later, once its frame has finished.
    func encode(colour: MTLTexture, sampleCount: Int, camera: OrbitCamera, jitter: SIMD2<Float>,
                resetHistory: Bool, exposureScale: Float, on commandBuffer: MTLCommandBuffer) {
        let slot = encodeCount % exposures.count
        encodeCount += 1
        let exposure = exposures[slot]
        if exposureScale != exposureValues[slot] {
            var value = Float16(exposureScale)
            exposure.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &value, bytesPerRow: 2)
            exposureValues[slot] = exposureScale
        }
        // Average and clamp `colour` to finite half-float headroom before MetalFX so its
        // rgba16Float output never overflows on bright highlights or large sample counts.
        if let encoder = commandBuffer.makeComputeCommandEncoder() {
            var count = UInt32(clamping: max(sampleCount, 1))
            encoder.setComputePipelineState(preparePipeline)
            encoder.setTexture(colour, index: 0)
            encoder.setTexture(input, index: 1)
            encoder.setBytes(&count, length: MemoryLayout<UInt32>.stride, index: 0)
            let groupWidth = preparePipeline.threadExecutionWidth
            let groupHeight = preparePipeline.maxTotalThreadsPerThreadgroup / groupWidth
            encoder.dispatchThreads(MTLSize(width: inputWidth, height: inputHeight, depth: 1),
                                    threadsPerThreadgroup: MTLSize(width: groupWidth, height: groupHeight, depth: 1))
            encoder.endEncoding()
        }
        let aspect = Double(inputWidth) / Double(inputHeight)
        scaler.colorTexture = input
        scaler.depthTexture = guides.depth
        scaler.motionTexture = guides.motion
        scaler.normalTexture = guides.normal
        scaler.diffuseAlbedoTexture = guides.albedo
        scaler.specularAlbedoTexture = guides.specularAlbedo
        scaler.roughnessTexture = guides.roughness
        scaler.exposureTexture = exposure
        scaler.preExposure = 1
        scaler.outputTexture = output
        scaler.motionVectorScaleX = 1  // the motion guide is in input pixels
        scaler.motionVectorScaleY = 1
        // MetalFX wants the shift from the pixel centre, in pixels, the opposite way to ours:
        // measured (step 6; docs/features/rendering.md), the reverse sign came out sharpest, at half and full size.
        scaler.jitterOffsetX = 0.5 - jitter.x
        scaler.jitterOffsetY = 0.5 - jitter.y
        scaler.worldToViewMatrix = camera.worldToViewMatrix
        scaler.viewToClipMatrix = camera.viewToClipMatrix(aspect: aspect)
        scaler.isDepthReversed = true
        scaler.shouldResetHistory = resetHistory
        scaler.encode(commandBuffer: commandBuffer)
    }

    /// The frame's shift within the pixel, from the Halton sequence (bases 2 and 3): a
    /// well-spread set of points that covers the pixel evenly within a few frames, which is
    /// what temporal upscalers expect. Repeats every 32 frames, a common choice.
    static func jitter(frame: Int) -> SIMD2<Float> {
        let index = frame % 32 + 1  // index 0 would be (0, 0) every cycle
        return SIMD2(halton(index, base: 2), halton(index, base: 3))
    }

    private static func halton(_ index: Int, base: Int) -> Float {
        var result: Float = 0, fraction: Float = 1, i = index
        while i > 0 {
            fraction /= Float(base)
            result += fraction * Float(i % base)
            i /= base
        }
        return result
    }
}
