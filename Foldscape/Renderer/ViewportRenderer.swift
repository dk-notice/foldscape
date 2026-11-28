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
/// With Denoise on (shaded view only), the MetalFX denoiser (`Denoiser`) cleans the picture:
/// - Preview: each frame is one fresh sample, which a denoiser cleans and enlarges to the
///   window's size. It averages over time itself, following the motion guide while the camera
///   moves. Its memory of earlier frames is wiped whenever they stop showing the same thing:
///   anything but the camera changed.
/// - Refine: a second, full-size denoiser cleans the running average, and the picture shown
///   is a blend that moves from the denoised image to the raw average as samples build up
///   (`denoisedWeight`). The guide images are written once, by the first sample, through
///   pixel centres, so they're free of noise and jitter.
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
    /// Counts every frame drawn: the random offset that gives each preview frame fresh noise,
    /// and the index of its jitter.
    private var frameCounter = 0
    private var previewDenoiser = DenoiserSlot()
    private var stillDenoiser = DenoiserSlot()
    /// True while the preview denoiser's memory holds frames of the picture now being drawn.
    /// (The still denoiser starts fresh with each refine, at sample 0.)
    private var previewHistoryIsValid = false

    /// A denoiser made when its sizes are first seen, and again when they change.
    private struct DenoiserSlot {
        /// Nil if MetalFX can't denoise at these sizes (the picture is then shown raw).
        var denoiser: Denoiser?
        /// Input width, height, output width, height: a size MetalFX refuses isn't retried every frame.
        var sizes: [Int] = []
        /// True on the frame a new denoiser was made: its memory is empty.
        var isNew = false

        mutating func denoiser(_ renderer: Renderer, from input: MTLTexture, toWidth width: Int, height: Int) -> Denoiser? {
            let wanted = [input.width, input.height, width, height]
            isNew = wanted != sizes
            if !isNew { return denoiser }
            sizes = wanted
            denoiser = Denoiser(device: renderer.device, commandQueue: renderer.commandQueue,
                                inputWidth: input.width, inputHeight: input.height,
                                outputWidth: width, outputHeight: height)
            return denoiser
        }
    }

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
            if let lastInputs, inputs.changedMoreThanCamera(since: lastInputs) { previewHistoryIsValid = false }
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
        let denoises = inputs.denoise && inputs.debugView == .shaded
        let previewDenoiser = isPreview && denoises
            ? self.previewDenoiser.denoiser(renderer, from: accumulation, toWidth: inputs.width, height: inputs.height)
            : nil
        if let previewDenoiser {
            // A fresh one-sample frame every time: the denoiser does the averaging.
            let jitter = Denoiser.jitter(frame: frameCounter)
            renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer,
                                  scene: inputs.scene, debugView: inputs.debugView, randomOffset: frameCounter,
                                  jitter: jitter, guides: previewDenoiser.guides, previousCamera: previousCamera)
            previewDenoiser.encode(colour: accumulation, sampleCount: 1, camera: inputs.scene.camera, jitter: jitter,
                                   resetHistory: !previewHistoryIsValid || self.previewDenoiser.isNew,
                                   on: commandBuffer)
            renderer.encodePresent(from: accumulation, sampleCount: 1, into: drawable.texture, on: commandBuffer,
                                   debugView: inputs.debugView, denoised: previewDenoiser.output)
            previewHistoryIsValid = true
            sampleCount = 0  // each frame stands alone; the count below makes it 1
        } else {
            let stillDenoiser = !isPreview && denoises
                ? self.stillDenoiser.denoiser(renderer, from: accumulation, toWidth: inputs.width, height: inputs.height)
                : nil
            // The camera is still while refining, so the guides have no motion; written once.
            let writesGuides = stillDenoiser != nil && sampleCount == 0
            renderer.encodeSample(into: accumulation, sampleIndex: sampleCount, on: commandBuffer,
                                  scene: inputs.scene, debugView: inputs.debugView,
                                  guides: writesGuides ? stillDenoiser?.guides : nil,
                                  previousCamera: writesGuides ? nil : previousCamera)
            let weight = Self.denoisedWeight(samples: sampleCount + 1)
            if let stillDenoiser, weight > 0 {
                stillDenoiser.encode(colour: accumulation, sampleCount: sampleCount + 1, camera: inputs.scene.camera,
                                     jitter: SIMD2(0.5, 0.5), resetHistory: sampleCount == 0, on: commandBuffer)
                renderer.encodePresent(from: accumulation, sampleCount: sampleCount + 1, into: drawable.texture,
                                       on: commandBuffer, debugView: inputs.debugView,
                                       denoised: stillDenoiser.output, denoisedSampleCount: sampleCount + 1,
                                       denoisedWeight: weight)
            } else {
                renderer.encodePresent(from: accumulation, sampleCount: sampleCount + 1, into: drawable.texture,
                                       on: commandBuffer, debugView: inputs.debugView)
            }
            previewHistoryIsValid = false  // the preview denoiser missed this frame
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

    /// How much of the still picture is the denoised image after `samples` samples; the rest
    /// is the raw average. All denoised at 1 sample (matching the preview), half at about 11,
    /// none from 128, after which the denoiser no longer runs.
    /// Why fade at all: the denoiser smooths away fine detail along with the noise, so its
    /// error against a clean render levels off, while the raw average's keeps falling. Measured
    /// (step 6 note): raw is better from about 8 samples; the best blend falls roughly evenly
    /// with log₂(samples), from 0.8 at 1–2 samples to 0 at 128.
    static func denoisedWeight(samples: Int) -> Float {
        max(0, 1 - log2(Float(max(samples, 1))) / Float(fadeOutSamplesLog2))
    }
    private static let fadeOutSamplesLog2 = 7  // 128 samples

    /// The cached accumulation image at this size, made anew if the size changed.
    private func texture(_ cached: inout MTLTexture?, _ width: Int, _ height: Int) -> MTLTexture {
        let width = max(width, 1), height = max(height, 1)
        if let texture = cached, texture.width == width, texture.height == height { return texture }
        let texture = renderer.makeAccumulation(width: width, height: height)
        cached = texture
        return texture
    }
}
