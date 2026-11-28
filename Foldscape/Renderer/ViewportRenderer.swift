import MetalKit

/// Draws into the window. Once per frame the view calls `draw(in:)`, which takes a snapshot
/// of the camera, fractal and debug view and has the `Renderer` draw it straight into the
/// window's drawable.
final class ViewportRenderer: NSObject, MTKViewDelegate {
    private let renderer: Renderer
    private let startTime = CACurrentMediaTime()
    /// Hand the renderer a copy of the current model each frame. The renderer only ever
    /// reads them; edits happen in the UI, so data flows one way.
    private let cameraSnapshot: () -> OrbitCamera
    private let fractalSnapshot: () -> Fractal
    private let debugViewSnapshot: () -> DebugView

    init(view: MTKView,
         renderer: Renderer,
         cameraSnapshot: @escaping () -> OrbitCamera,
         fractalSnapshot: @escaping () -> Fractal,
         debugViewSnapshot: @escaping () -> DebugView) {
        self.renderer = renderer
        self.cameraSnapshot = cameraSnapshot
        self.fractalSnapshot = fractalSnapshot
        self.debugViewSnapshot = debugViewSnapshot

        view.device = renderer.device
        view.colorPixelFormat = Renderer.pixelFormat
        // A compute kernel writes into the drawable directly, which needs it to be
        // an ordinary writable texture rather than a display-only one.
        view.framebufferOnly = false
        super.init()
        view.delegate = self
    }

    // Nothing is cached per size yet; draw(in:) reads the size fresh every frame.
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        // The drawable is measured in pixels, so on a Retina screen this is twice
        // the window's size in points. Using it keeps the image sharp.
        guard let drawable = view.currentDrawable,
              let commandBuffer = renderer.commandQueue.makeCommandBuffer()
        else { return }
        renderer.encodeFrame(into: drawable.texture, on: commandBuffer,
                             camera: cameraSnapshot(), fractal: fractalSnapshot(),
                             debugView: debugViewSnapshot(),
                             time: Float(CACurrentMediaTime() - startTime))
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}
