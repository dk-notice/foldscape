import MetalKit

/// Owns every Metal object. Once per frame the view calls `draw(in:)`, which fills
/// `FrameUniforms` and runs the gradient kernel straight into the window's drawable.
final class Renderer: NSObject, MTKViewDelegate {
    private let commandQueue: MTLCommandQueue
    private let gradientPipeline: MTLComputePipelineState
    private let startTime = CACurrentMediaTime()

    init(view: MTKView) {
        // No Metal means no app, so failing loudly beats limping on with a blank window.
        guard let device = MTLCreateSystemDefaultDevice() else { fatalError("Metal is not available") }
        guard let queue = device.makeCommandQueue() else { fatalError("Could not create a command queue") }
        // The default library holds every .metal file compiled into the app.
        guard let function = device.makeDefaultLibrary()?.makeFunction(name: "drawGradient") else {
            fatalError("Shader function drawGradient not found")
        }
        do {
            gradientPipeline = try device.makeComputePipelineState(function: function)
        } catch {
            fatalError("Could not build the gradient pipeline: \(error)")
        }
        commandQueue = queue

        view.device = device
        view.colorPixelFormat = .bgra8Unorm
        // A compute kernel writes into the drawable directly, which needs it to be
        // an ordinary writable texture rather than a display-only one.
        view.framebufferOnly = false
        super.init()
        view.delegate = self
    }

    // Nothing is cached per size yet; draw(in:) reads the size fresh every frame.
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeComputeCommandEncoder()
        else { return }

        // The drawable is measured in pixels, so on a Retina screen this is twice
        // the window's size in points. Using it keeps the image sharp.
        let output = drawable.texture
        var frame = FrameUniforms(
            resolution: simd_uint2(UInt32(output.width), UInt32(output.height)),
            time: Float(CACurrentMediaTime() - startTime)
        )

        encoder.setComputePipelineState(gradientPipeline)
        encoder.setTexture(output, index: 0)
        encoder.setBytes(&frame, length: MemoryLayout<FrameUniforms>.stride, index: 0)

        // One thread per pixel, in groups the GPU likes. dispatchThreads handles the
        // ragged edge when the image size isn't a multiple of the group size.
        let groupWidth = gradientPipeline.threadExecutionWidth
        let groupHeight = gradientPipeline.maxTotalThreadsPerThreadgroup / groupWidth
        encoder.dispatchThreads(
            MTLSize(width: output.width, height: output.height, depth: 1),
            threadsPerThreadgroup: MTLSize(width: groupWidth, height: groupHeight, depth: 1)
        )
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}
