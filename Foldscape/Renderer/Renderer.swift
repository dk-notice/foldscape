import MetalKit

/// Owns every Metal object. Once per frame the view calls `draw(in:)`, which takes a
/// snapshot of the camera, fractal and debug view, fills the uniforms and runs the main kernel
/// straight into the window's drawable.
final class Renderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice
    private let library: MTLLibrary
    private let commandQueue: MTLCommandQueue
    /// One compiled kernel per iteration count, because the count is a function constant.
    /// Built the first time a count is drawn (a short pause), then reused.
    private var pipelines: [Int: MTLComputePipelineState] = [:]
    private let startTime = CACurrentMediaTime()
    /// Hands the renderer a copy of the current camera each frame. The renderer only ever
    /// reads it; edits happen in the UI, so data flows one way.
    private let cameraSnapshot: () -> OrbitCamera
    private let fractalSnapshot: () -> Fractal
    private let debugViewSnapshot: () -> DebugView

    init(view: MTKView,
         cameraSnapshot: @escaping () -> OrbitCamera,
         fractalSnapshot: @escaping () -> Fractal,
         debugViewSnapshot: @escaping () -> DebugView) {
        self.cameraSnapshot = cameraSnapshot
        self.fractalSnapshot = fractalSnapshot
        self.debugViewSnapshot = debugViewSnapshot
        // No Metal means no app, so failing loudly beats limping on with a blank window.
        guard let device = MTLCreateSystemDefaultDevice() else { fatalError("Metal is not available") }
        guard let queue = device.makeCommandQueue() else { fatalError("Could not create a command queue") }
        // The default library holds every .metal file compiled into the app.
        guard let library = device.makeDefaultLibrary() else { fatalError("No shader library in the app") }
        self.device = device
        self.library = library
        commandQueue = queue

        view.device = device
        // sRGB: the shader writes linear light and the GPU encodes it for the screen.
        view.colorPixelFormat = .bgra8Unorm_srgb
        // A compute kernel writes into the drawable directly, which needs it to be
        // an ordinary writable texture rather than a display-only one.
        view.framebufferOnly = false
        super.init()
        view.delegate = self
    }

    /// The kernel compiled for this iteration count, from the cache or built now.
    private func pipeline(iterations: Int) -> MTLComputePipelineState {
        if let cached = pipelines[iterations] { return cached }
        let constants = MTLFunctionConstantValues()
        var count = UInt32(iterations)
        constants.setConstantValue(&count, type: .uint, index: Int(FunctionConstantIterations.rawValue))
        do {
            let function = try library.makeFunction(name: "renderFrame", constantValues: constants)
            let built = try device.makeComputePipelineState(function: function)
            pipelines[iterations] = built
            return built
        } catch {
            fatalError("Could not build the render pipeline for \(iterations) iterations: \(error)")
        }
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
            time: Float(CACurrentMediaTime() - startTime),
            debugView: debugViewSnapshot()
        )
        var camera = CameraUniforms(cameraSnapshot())

        let renderPipeline = pipeline(iterations: fractalSnapshot().iterations)
        encoder.setComputePipelineState(renderPipeline)
        encoder.setTexture(output, index: 0)
        encoder.setBytes(&frame, length: MemoryLayout<FrameUniforms>.stride, index: 0)
        encoder.setBytes(&camera, length: MemoryLayout<CameraUniforms>.stride, index: 1)

        // One thread per pixel, in groups the GPU likes. dispatchThreads handles the
        // ragged edge when the image size isn't a multiple of the group size.
        let groupWidth = renderPipeline.threadExecutionWidth
        let groupHeight = renderPipeline.maxTotalThreadsPerThreadgroup / groupWidth
        encoder.dispatchThreads(
            MTLSize(width: output.width, height: output.height, depth: 1),
            threadsPerThreadgroup: MTLSize(width: groupWidth, height: groupHeight, depth: 1)
        )
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}
