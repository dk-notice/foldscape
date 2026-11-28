import MetalKit

/// Draws into the window, refining the picture over time. Once per frame the view calls
/// `draw(in:)`, which takes a snapshot of the scene and the viewing choices.
///
/// - Anything changed since the last frame (scene, debug view, window size): throw the
///   accumulated samples away and start again with the quick preview.
/// - Preview: the shaded view at half the resolution in each direction (a quarter of the
///   pixels, so about four times the frame rate), stretched to fill the window. While the
///   camera or a slider keeps moving, every frame is a fresh one-sample preview.
/// - Refine: once nothing has changed for `stillDelay`, start again at full resolution and
///   add one sample per frame. Once the sample target is reached it stops drawing, the
///   window keeps showing the last frame, and the GPU rests.
///
/// The debug views skip the preview: they're one cheap sample, sharp at once.
///
/// With Denoise on, each preview frame is instead one fresh sample, which the MetalFX
/// denoiser cleans and enlarges to the window's size (`Denoiser`). It averages over time
/// itself, following the motion guide while the camera moves. Its memory of earlier frames
/// is wiped whenever they stop showing the same thing: anything but the camera changed.
final class ViewportRenderer: NSObject, MTKViewDelegate {
    private let renderer: Renderer
    /// Hand the renderer a copy of the current scene each frame. The renderer only ever
    /// reads it; edits happen in the UI, so data flows one way.
    private let sceneSnapshot: () -> SceneModel
    private let debugViewSnapshot: () -> DebugView
    private let sampleTargetSnapshot: () -> Int
    private let denoiseSnapshot: () -> Bool
    private let progress: RenderProgress

    /// Pixels per preview pixel along each axis. 2 measured about 10 ms a frame in a
    /// large window where full resolution took about 40 (step 5 note).
    private static let previewScale = 2
    /// How long nothing must change before refining at full resolution. Short enough to feel
    /// immediate; long enough that a drag paused for a moment doesn't pay for a full-resolution
    /// frame before it moves on.
    private static let stillDelay: CFTimeInterval = 0.15

    /// Everything the picture depends on. Any change means a restart.
    private struct Inputs: Equatable {
        var scene: SceneModel
        var debugView: DebugView
        var denoise: Bool
        var width: Int
        var height: Int

        /// True if the picture changed other than by the camera moving: the denoiser's
        /// motion guide can follow a camera move, but nothing else.
        func changedMoreThanCamera(since other: Inputs) -> Bool {
            var moved = other
            moved.scene.camera = scene.camera
            return moved != self
        }
    }
    private var lastInputs: Inputs?
    private var lastChange: CFTimeInterval = 0
    private var isPreview = false
    /// Kept between restarts, so going between preview and refine doesn't reallocate.
    private var fullAccumulation: MTLTexture?
    private var previewAccumulation: MTLTexture?
    private var sampleCount = 0
    /// True from committing a frame until the GPU has finished it. One frame at a time: a
    /// heavy scene takes ~90 ms a sample, and with the usual three frames queued, the first
    /// preview after a change would wait behind a quarter of a second of stale samples.
    private var frameInFlight = false

    /// The camera of the last frame drawn, for the motion guide (kept here, never in the model).
    private var previousCamera: OrbitCamera?
    /// Counts every frame drawn: the random offset that gives each frame fresh noise, and the
    /// index of the frame's jitter.
    private var frameCounter = 0
    /// Made when the window's size is first seen, and again when it changes; nil if MetalFX
    /// can't denoise at this size (the preview is then shown raw).
    private var previewDenoiser: Denoiser?
    /// The sizes `previewDenoiser` was made for (input width, height, output width, height),
    /// so a size MetalFX refuses isn't retried every frame.
    private var previewDenoiserSizes: [Int] = []
    /// True while the denoiser's memory holds frames of the picture now being drawn.
    private var denoiserHistoryIsValid = false

    init(view: MTKView,
         renderer: Renderer,
         progress: RenderProgress,
         sceneSnapshot: @escaping () -> SceneModel,
         debugViewSnapshot: @escaping () -> DebugView,
         sampleTargetSnapshot: @escaping () -> Int,
         denoiseSnapshot: @escaping () -> Bool) {
        self.renderer = renderer
        self.progress = progress
        self.sceneSnapshot = sceneSnapshot
        self.debugViewSnapshot = debugViewSnapshot
        self.sampleTargetSnapshot = sampleTargetSnapshot
        self.denoiseSnapshot = denoiseSnapshot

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
        let inputs = Inputs(scene: sceneSnapshot(), debugView: debugViewSnapshot(), denoise: denoiseSnapshot(),
                            width: Int(view.drawableSize.width), height: Int(view.drawableSize.height))
        guard inputs.width > 0, inputs.height > 0 else { return }
        let now = CACurrentMediaTime()
        if inputs != lastInputs {
            if let lastInputs, inputs.changedMoreThanCamera(since: lastInputs) { denoiserHistoryIsValid = false }
            lastInputs = inputs
            lastChange = now
            restart(preview: inputs.debugView == .shaded)
        } else if isPreview && now - lastChange >= Self.stillDelay {
            restart(preview: false)
        }

        // The debug views have no noise to average away: one sample is the finished picture.
        // The preview keeps refining (cheaply) until the full-resolution restart.
        let target = inputs.debugView == .shaded ? max(sampleTargetSnapshot(), 1) : 1
        progress.report(samples: sampleCount, target: target, isPreview: isPreview)
        guard isPreview || sampleCount < target, !frameInFlight else { return }

        let accumulation = isPreview
            ? texture(&previewAccumulation, inputs.width / Self.previewScale, inputs.height / Self.previewScale)
            : texture(&fullAccumulation, inputs.width, inputs.height)
        guard let drawable = view.currentDrawable,
              drawable.texture.width == inputs.width, drawable.texture.height == inputs.height,
              let commandBuffer = renderer.commandQueue.makeCommandBuffer()
        else { return }
        let denoiser = isPreview && inputs.denoise && inputs.debugView == .shaded
            ? self.denoiser(from: accumulation, toWidth: inputs.width, height: inputs.height)
            : nil
        if let denoiser {
            // A fresh one-sample frame every time: the denoiser does the averaging.
            let jitter = Denoiser.jitter(frame: frameCounter)
            renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer,
                                  scene: inputs.scene, debugView: inputs.debugView, previousCamera: previousCamera,
                                  denoiser: .init(randomOffset: frameCounter, jitter: jitter, guides: denoiser.guides))
            denoiser.encode(colour: accumulation, camera: inputs.scene.camera, jitter: jitter,
                            resetHistory: !denoiserHistoryIsValid, on: commandBuffer)
            renderer.encodePresent(from: denoiser.output, sampleCount: 1, into: drawable.texture,
                                   on: commandBuffer, debugView: inputs.debugView)
            denoiserHistoryIsValid = true
            sampleCount = 0  // each frame stands alone; the count below makes it 1
        } else {
            renderer.encodeSample(into: accumulation, sampleIndex: sampleCount, on: commandBuffer,
                                  scene: inputs.scene, debugView: inputs.debugView, previousCamera: previousCamera)
            renderer.encodePresent(from: accumulation, sampleCount: sampleCount + 1, into: drawable.texture,
                                   on: commandBuffer, debugView: inputs.debugView)
            denoiserHistoryIsValid = false  // the denoiser missed this frame
        }
        previousCamera = inputs.scene.camera
        frameCounter += 1
        sampleCount += 1
        // The handler runs on a Metal thread once the GPU is done; the report lives on the main thread.
        let preview = isPreview
        frameInFlight = true
        commandBuffer.addCompletedHandler { @Sendable [weak self, progress] buffer in
            let milliseconds = (buffer.gpuEndTime - buffer.gpuStartTime) * 1000
            Task { @MainActor in
                self?.frameInFlight = false
                progress.recordGPUTime(milliseconds: milliseconds, isPreview: preview)
            }
        }
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    private func restart(preview: Bool) {
        isPreview = preview
        sampleCount = 0
    }

    /// The preview's denoiser, from the accumulation's size to the window's, made anew if
    /// either size changed.
    private func denoiser(from accumulation: MTLTexture, toWidth width: Int, height: Int) -> Denoiser? {
        let sizes = [accumulation.width, accumulation.height, width, height]
        if sizes == previewDenoiserSizes { return previewDenoiser }
        previewDenoiserSizes = sizes
        previewDenoiser = Denoiser(device: renderer.device, commandQueue: renderer.commandQueue,
                                   inputWidth: accumulation.width, inputHeight: accumulation.height,
                                   outputWidth: width, outputHeight: height)
        denoiserHistoryIsValid = false
        return previewDenoiser
    }

    /// The cached accumulation image at this size, made anew if the size changed.
    private func texture(_ cached: inout MTLTexture?, _ width: Int, _ height: Int) -> MTLTexture {
        let width = max(width, 1), height = max(height, 1)
        if let texture = cached, texture.width == width, texture.height == height { return texture }
        let texture = renderer.makeAccumulation(width: width, height: height)
        cached = texture
        return texture
    }
}
