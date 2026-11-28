import MetalKit

/// Draws into the window, refining the picture over time. Once per frame the view calls
/// `draw(in:)`, which takes a snapshot of the scene and the viewing choices. If anything
/// differs from the last frame (scene, debug view, window size) the accumulated samples are
/// thrown away and refining starts again; otherwise one more sample is added. Once the
/// sample target is reached it stops drawing, the window keeps showing the last frame, and
/// the GPU rests.
final class ViewportRenderer: NSObject, MTKViewDelegate {
    private let renderer: Renderer
    /// Hand the renderer a copy of the current scene each frame. The renderer only ever
    /// reads it; edits happen in the UI, so data flows one way.
    private let sceneSnapshot: () -> SceneModel
    private let debugViewSnapshot: () -> DebugView
    private let sampleTargetSnapshot: () -> Int
    private let progress: RenderProgress

    /// Everything the accumulated samples depend on. Any change means a restart.
    private struct Inputs: Equatable {
        var scene: SceneModel
        var debugView: DebugView
        var width: Int
        var height: Int
    }
    private var accumulated: Inputs?
    private var accumulation: MTLTexture?
    private var sampleCount = 0

    init(view: MTKView,
         renderer: Renderer,
         progress: RenderProgress,
         sceneSnapshot: @escaping () -> SceneModel,
         debugViewSnapshot: @escaping () -> DebugView,
         sampleTargetSnapshot: @escaping () -> Int) {
        self.renderer = renderer
        self.progress = progress
        self.sceneSnapshot = sceneSnapshot
        self.debugViewSnapshot = debugViewSnapshot
        self.sampleTargetSnapshot = sampleTargetSnapshot

        view.device = renderer.device
        view.colorPixelFormat = Renderer.pixelFormat
        // A compute kernel writes into the drawable directly, which needs it to be
        // an ordinary writable texture rather than a display-only one.
        view.framebufferOnly = false
        super.init()
        view.delegate = self
    }

    // The size is part of `Inputs`, so draw(in:) notices a resize by itself.
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        // The drawable is measured in pixels, so on a Retina screen this is twice
        // the window's size in points. Using it keeps the image sharp.
        let inputs = Inputs(scene: sceneSnapshot(), debugView: debugViewSnapshot(),
                            width: Int(view.drawableSize.width), height: Int(view.drawableSize.height))
        guard inputs.width > 0, inputs.height > 0 else { return }
        if inputs != accumulated { restart(for: inputs) }

        // The debug views have no noise to average away: one sample is the finished picture.
        let target = inputs.debugView == .shaded ? max(sampleTargetSnapshot(), 1) : 1
        progress.report(samples: sampleCount, target: target)
        guard sampleCount < target else { return }

        guard let accumulation,
              let drawable = view.currentDrawable,
              drawable.texture.width == accumulation.width, drawable.texture.height == accumulation.height,
              let commandBuffer = renderer.commandQueue.makeCommandBuffer()
        else { return }
        renderer.encodeSample(into: accumulation, sampleIndex: sampleCount, on: commandBuffer,
                              scene: inputs.scene, debugView: inputs.debugView)
        renderer.encodePresent(from: accumulation, sampleCount: sampleCount + 1, into: drawable.texture,
                               on: commandBuffer, debugView: inputs.debugView)
        sampleCount += 1
        // The handler runs on a Metal thread once the GPU is done; the report lives on the main thread.
        commandBuffer.addCompletedHandler { @Sendable [progress] buffer in
            let milliseconds = (buffer.gpuEndTime - buffer.gpuStartTime) * 1000
            Task { @MainActor in progress.recordGPUTime(milliseconds: milliseconds) }
        }
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    private func restart(for inputs: Inputs) {
        if accumulation?.width != inputs.width || accumulation?.height != inputs.height {
            accumulation = renderer.makeAccumulation(width: inputs.width, height: inputs.height)
        }
        accumulated = inputs
        sampleCount = 0
    }
}
