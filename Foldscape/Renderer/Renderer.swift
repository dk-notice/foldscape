import Metal
import QuartzCore

/// Owns every Metal object and turns one snapshot of the model into one image.
/// It doesn't know where the image goes: `ViewportRenderer` aims it at the window each
/// frame, and `renderOffscreen` at a texture in memory (the reference-image tests, and
/// later the final render).
final class Renderer {
    let device: MTLDevice
    private let library: MTLLibrary
    let commandQueue: MTLCommandQueue
    /// One compiled kernel per iteration count, because the count is a function constant.
    /// Built the first time a count is drawn (a short pause), or ahead of time by
    /// `buildAllPipelinesInBackground`, then reused.
    private var pipelines: [Int: MTLComputePipelineState] = [:]

    /// sRGB: the shader writes linear light and the GPU encodes it for the screen.
    static let pixelFormat = MTLPixelFormat.bgra8Unorm_srgb

    init() {
        // No Metal means no app, so failing loudly beats limping on with a blank window.
        guard let device = MTLCreateSystemDefaultDevice() else { fatalError("Metal is not available") }
        guard let queue = device.makeCommandQueue() else { fatalError("Could not create a command queue") }
        // The default library holds every .metal file compiled into the app.
        guard let library = device.makeDefaultLibrary() else { fatalError("No shader library in the app") }
        self.device = device
        self.library = library
        commandQueue = queue
    }

    /// The kernel compiled for this iteration count, from the cache or built now.
    private func pipeline(iterations: Int) -> MTLComputePipelineState {
        if let cached = pipelines[iterations] { return cached }
        let built = Self.makePipeline(iterations: iterations, library: library, device: device)
        pipelines[iterations] = built
        return built
    }

    /// Builds the kernel for every iteration count the model allows, off the main thread,
    /// so dragging the iterations slider doesn't stall on each new count. A count drawn
    /// before its turn here is built on the spot as usual, and the later copy is dropped.
    func buildAllPipelinesInBackground() {
        let library = library, device = device
        Task.detached(priority: .utility) { [weak self] in
            for iterations in Fractal.iterationRange {
                let built = Self.makePipeline(iterations: iterations, library: library, device: device)
                await MainActor.run {
                    guard let self, self.pipelines[iterations] == nil else { return }
                    self.pipelines[iterations] = built
                }
            }
        }
    }

    nonisolated private static func makePipeline(iterations: Int, library: MTLLibrary,
                                                 device: MTLDevice) -> MTLComputePipelineState {
        let constants = MTLFunctionConstantValues()
        var count = UInt32(iterations)
        constants.setConstantValue(&count, type: .uint, index: Int(FunctionConstantIterations.rawValue))
        do {
            let function = try library.makeFunction(name: "renderFrame", constantValues: constants)
            return try device.makeComputePipelineState(function: function)
        } catch {
            fatalError("Could not build the render pipeline for \(iterations) iterations: \(error)")
        }
    }

    /// Encodes the main kernel: one GPU thread per pixel of `output`, which must be a
    /// writable texture in `pixelFormat`.
    func encodeFrame(into output: MTLTexture, on commandBuffer: MTLCommandBuffer,
                     scene: SceneModel, debugView: DebugView, time: Float) {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        var frame = FrameUniforms(
            resolution: simd_uint2(UInt32(output.width), UInt32(output.height)),
            time: time,
            debugView: debugView
        )
        var cameraUniforms = CameraUniforms(scene.camera)
        var fractalUniforms = FractalUniforms(scene.fractal)

        let renderPipeline = pipeline(iterations: scene.fractal.iterations)
        encoder.setComputePipelineState(renderPipeline)
        encoder.setTexture(output, index: 0)
        encoder.setBytes(&frame, length: MemoryLayout<FrameUniforms>.stride, index: 0)
        encoder.setBytes(&cameraUniforms, length: MemoryLayout<CameraUniforms>.stride, index: 1)
        encoder.setBytes(&fractalUniforms, length: MemoryLayout<FractalUniforms>.stride, index: 2)

        // One thread per pixel, in groups the GPU likes. dispatchThreads handles the
        // ragged edge when the image size isn't a multiple of the group size.
        let groupWidth = renderPipeline.threadExecutionWidth
        let groupHeight = renderPipeline.maxTotalThreadsPerThreadgroup / groupWidth
        encoder.dispatchThreads(
            MTLSize(width: output.width, height: output.height, depth: 1),
            threadsPerThreadgroup: MTLSize(width: groupWidth, height: groupHeight, depth: 1)
        )
        encoder.endEncoding()
    }

    /// Renders one image into memory, without a window, and waits for the GPU to finish.
    /// The result is in `pixelFormat` (8-bit BGRA, sRGB-encoded) and readable by the CPU.
    func renderOffscreen(width: Int, height: Int,
                         scene: SceneModel, debugView: DebugView) -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: Self.pixelFormat, width: width, height: height, mipmapped: false)
        descriptor.usage = [.shaderWrite]
        descriptor.storageMode = .shared  // Apple Silicon shares memory, so the CPU can read it back
        guard let output = device.makeTexture(descriptor: descriptor),
              let commandBuffer = commandQueue.makeCommandBuffer()
        else { fatalError("Could not create an offscreen texture") }
        encodeFrame(into: output, on: commandBuffer,
                    scene: scene, debugView: debugView, time: 0)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        return output
    }
}
