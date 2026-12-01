import MetalKit

/// Draws into the window, refining the picture over time. Once per frame the view calls
/// `draw(in:)`, which takes a snapshot of the scene and the viewing choices.
///
/// - Anything changed since the last frame (scene, debug view, window size): throw the
///   accumulated samples away and start again with the quick preview. Post settings are the
///   exception, like the screen's HDR headroom: they only change the present pass, so they
///   never restart (`presentAgain`).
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
    private let hdrSnapshot: () -> Bool
    private let finalRenderRunningSnapshot: () -> Bool
    private let progress: RenderProgress

    /// Pixels per preview pixel along each axis. 2 measured about 10 ms a frame in a
    /// large window where full resolution took about 40 (step 5 note).
    private let previewScale = SpeedExperiment.current.previewScale
    private let experiment = SpeedExperiment.current
    private let benchmark = SpeedExperiment.current.benchmarkSeconds.map { OrbitBenchmark(seconds: $0) }
    /// How long nothing must change before refining at full resolution. Short enough to feel
    /// immediate; long enough that a drag paused for a moment doesn't pay for a full-resolution
    /// frame before it moves on.
    private static let stillDelay: CFTimeInterval = 0.15

    /// Everything the samples depend on (the scene without its post settings). Any change means a restart.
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
    /// Frames committed whose GPU work hasn't finished. One at a time by default: a heavy scene
    /// takes ~90 ms a sample, and with the usual three frames queued, the first preview after a
    /// change would wait behind a quarter of a second of stale samples. Step 18a's experiment
    /// (`SpeedExperiment.framesInFlight`) allows up to three.
    private var framesInFlight = 0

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
         denoiseSnapshot: @escaping () -> Bool,
         hdrSnapshot: @escaping () -> Bool,
         finalRenderRunningSnapshot: @escaping () -> Bool) {
        self.renderer = renderer
        self.progress = progress
        self.sceneSnapshot = sceneSnapshot
        self.debugViewSnapshot = debugViewSnapshot
        self.sampleTargetSnapshot = sampleTargetSnapshot
        self.denoiseSnapshot = denoiseSnapshot
        self.hdrSnapshot = hdrSnapshot
        self.finalRenderRunningSnapshot = finalRenderRunningSnapshot

        view.device = renderer.device
        view.colorPixelFormat = Renderer.windowPixelFormat
        // Linear light with sRGB's colours, extended past 1 for HDR: what the present pass writes.
        // Tagging it lets macOS convert to the screen's colours (a P3 screen shows sRGB red as
        // sRGB red, as saved images look in Preview).
        view.colorspace = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)
        // A compute kernel writes into the drawable directly, which needs it to be
        // an ordinary writable texture rather than a display-only one.
        view.framebufferOnly = false
        if let rate = experiment.framesPerSecond { view.preferredFramesPerSecond = rate }
        renderer.sampleGroupWidth = experiment.groupWidth
        super.init()
        view.delegate = self
    }

    // The size is part of `Inputs`, so draw(in:) notices a resize by itself.
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        // Post settings and the screen's HDR headroom only change the present pass, so they're
        // kept out of `Inputs`: changing them never restarts the picture. The next present
        // picks them up, or, once nothing else is being drawn, `presentAgain`.
        let now = CACurrentMediaTime()
        var scene = sceneSnapshot()
        if let benchmark { scene.camera = benchmark.camera(scene.camera, at: now) }
        let look = Look(post: scene.post, headroom: headroom(of: view))
        scene.post = Post()
        // The drawable is measured in pixels, so on a Retina screen this is twice
        // the window's size in points. Using it keeps the image sharp.
        let inputs = Inputs(scene: scene, debugView: debugViewSnapshot(), denoise: denoiseSnapshot(),
                            width: Int(view.drawableSize.width), height: Int(view.drawableSize.height))
        guard inputs.width > 0, inputs.height > 0 else { return }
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
        var target = inputs.debugView == .shaded ? max(sampleTargetSnapshot(), 1) : 1
        // While a final render runs, the window stops where its picture is already clean
        // (the denoiser has faded out) and leaves the rest of the GPU to the render. Raising
        // the target afterwards carries on from here: the target isn't part of `Inputs`.
        if finalRenderRunningSnapshot() { target = min(target, Self.samplesDuringFinalRender) }
        progress.report(samples: sampleCount, target: target, isPreview: isPreview,
                        pixelSize: SIMD2(inputs.width, inputs.height))
        guard framesInFlight < experiment.framesInFlight else { return }
        guard isPreview || sampleCount < target else {
            presentAgain(look, in: view)
            return
        }

        let accumulation = isPreview
            ? texture(&previewAccumulation, inputs.width / previewScale, inputs.height / previewScale)
            : texture(&fullAccumulation, inputs.width, inputs.height)
        guard let drawable = view.currentDrawable,
              drawable.texture.width == inputs.width, drawable.texture.height == inputs.height,
              let commandBuffer = renderer.commandQueue.makeCommandBuffer()
        else { return }
        let denoises = inputs.denoise && inputs.debugView == .shaded
        let previewDenoiser = isPreview && denoises
            ? self.previewDenoiser.denoiser(renderer, from: accumulation, toWidth: inputs.width, height: inputs.height)
            : nil
        var presented = Presented(accumulation: accumulation, sampleCount: sampleCount + 1,
                                  debugView: inputs.debugView, look: look)
        // Step 18a's experiments touch only preview frames.
        var sampleScene = inputs.scene
        if isPreview, let bounces = experiment.previewBounces {
            sampleScene.lighting.bounces = min(sampleScene.lighting.bounces, bounces)
        }
        let relaxation = isPreview ? experiment.marchRelaxation : 1
        if let previewDenoiser {
            // A fresh one-sample frame every time: the denoiser does the averaging.
            let jitter = Denoiser.jitter(frame: frameCounter)
            renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer,
                                  scene: sampleScene, debugView: inputs.debugView, randomOffset: frameCounter,
                                  jitter: jitter, guides: previewDenoiser.guides, previousCamera: previousCamera,
                                  marchRelaxation: relaxation)
            previewDenoiser.encode(colour: accumulation, sampleCount: 1, camera: inputs.scene.camera, jitter: jitter,
                                   resetHistory: !previewHistoryIsValid || self.previewDenoiser.isNew,
                                   exposureScale: Float(look.post.exposureScale), on: commandBuffer)
            presented.sampleCount = 1
            presented.denoised = previewDenoiser.output
            previewHistoryIsValid = true
            sampleCount = 0  // each frame stands alone; the count below makes it 1
        } else {
            let stillDenoiser = !isPreview && denoises
                ? self.stillDenoiser.denoiser(renderer, from: accumulation, toWidth: inputs.width, height: inputs.height)
                : nil
            // The camera is still while refining, so the guides have no motion; written once.
            let writesGuides = stillDenoiser != nil && sampleCount == 0
            renderer.encodeSample(into: accumulation, sampleIndex: sampleCount, on: commandBuffer,
                                  scene: sampleScene, debugView: inputs.debugView,
                                  guides: writesGuides ? stillDenoiser?.guides : nil,
                                  previousCamera: writesGuides ? nil : previousCamera,
                                  marchRelaxation: relaxation)
            let weight = Self.denoisedWeight(samples: sampleCount + 1)
            if let stillDenoiser, weight > 0 {
                stillDenoiser.encode(colour: accumulation, sampleCount: sampleCount + 1, camera: inputs.scene.camera,
                                     jitter: SIMD2(0.5, 0.5), resetHistory: sampleCount == 0,
                                     exposureScale: Float(look.post.exposureScale), on: commandBuffer)
                presented.denoised = stillDenoiser.output
                presented.denoisedSampleCount = sampleCount + 1
                presented.denoisedWeight = weight
            }
            previewHistoryIsValid = false  // the preview denoiser missed this frame
        }
        encodePresent(presented, into: drawable.texture, on: commandBuffer)
        previousCamera = inputs.scene.camera
        frameCounter += 1
        sampleCount += 1
        commit(commandBuffer, drawable, recordingTimeFor: isPreview)
    }

    /// What the last present pass drew from: enough to draw it again with other post settings.
    /// The textures aren't written again until the next sample, which restarts or adds to them.
    private struct Presented {
        var accumulation: MTLTexture
        var sampleCount: Int
        var debugView: DebugView
        var look: Look
        var denoised: MTLTexture?
        var denoisedSampleCount = 1
        var denoisedWeight: Float = 1
    }
    private var lastPresented: Presented?

    private func encodePresent(_ presented: Presented, into output: MTLTexture, on commandBuffer: MTLCommandBuffer) {
        renderer.encodePresent(from: presented.accumulation, sampleCount: presented.sampleCount, into: output,
                               on: commandBuffer, debugView: presented.debugView, post: presented.look.post,
                               headroom: presented.look.headroom, denoised: presented.denoised, denoisedSampleCount: presented.denoisedSampleCount,
                               denoisedWeight: presented.denoisedWeight)
        lastPresented = presented
    }

    /// How the samples are shown: the post settings and the screen's HDR headroom.
    private struct Look: Equatable {
        var post: Post
        var headroom: Float
    }

    /// How much brighter than white the window's screen can show right now, if HDR is on.
    /// macOS only grants headroom to windows that ask for it, and changes it as the screen's
    /// brightness changes (a brighter backlight leaves less room above white), so it's read
    /// every frame. Capped at `maxHeadroom`: past about 4× a highlight glares rather than glows.
    private func headroom(of view: MTKView) -> Float {
        let hdr = hdrSnapshot()
        if let layer = view.layer as? CAMetalLayer, layer.wantsExtendedDynamicRangeContent != hdr {
            layer.wantsExtendedDynamicRangeContent = hdr
        }
        guard hdr, let screen = view.window?.screen else { return 1 }
        return min(Float(screen.maximumExtendedDynamicRangeColorComponentValue), Self.maxHeadroom)
    }
    static let maxHeadroom: Float = 4

    /// The picture is finished (or resting at its target) but the look changed: run
    /// only the present pass again on the samples already gathered. Nothing is lost, and it
    /// costs a fraction of a millisecond, so a post slider follows the mouse at full speed.
    private func presentAgain(_ look: Look, in view: MTKView) {
        guard var presented = lastPresented, presented.look != look,
              let drawable = view.currentDrawable,
              drawable.texture.width == lastInputs?.width, drawable.texture.height == lastInputs?.height,
              let commandBuffer = renderer.commandQueue.makeCommandBuffer()
        else { return }
        presented.look = look
        encodePresent(presented, into: drawable.texture, on: commandBuffer)
        commit(commandBuffer, drawable, recordingTimeFor: nil)
    }

    /// Presents and commits, one frame at a time. `recordingTimeFor`: whether the frame was a
    /// preview, for the GPU-time readout; nil for a frame that drew no sample.
    private func commit(_ commandBuffer: MTLCommandBuffer, _ drawable: CAMetalDrawable, recordingTimeFor preview: Bool?) {
        // The handler runs on a Metal thread once the GPU is done; the report lives on the main thread.
        framesInFlight += 1
        commandBuffer.addCompletedHandler { @Sendable [weak self, progress, benchmark] buffer in
            let milliseconds = (buffer.gpuEndTime - buffer.gpuStartTime) * 1000
            Task { @MainActor in
                self?.framesInFlight -= 1
                if let preview { progress.recordGPUTime(milliseconds: milliseconds, isPreview: preview) }
                if preview == true { benchmark?.recordGPUTime(milliseconds: milliseconds) }
            }
        }
        if preview == true {
            drawable.addPresentedHandler { @Sendable [progress, benchmark] drawable in
                let time = drawable.presentedTime  // 0 if the frame was dropped, never shown
                guard time > 0 else { return }
                Task { @MainActor in
                    progress.recordPreviewPresented(at: time)
                    benchmark?.recordPresented(at: time)
                }
            }
        }
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    private func restart(preview: Bool) {
        isPreview = preview
        sampleCount = 0
        lastPresented = nil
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
    static let samplesDuringFinalRender = 1 << fadeOutSamplesLog2

    /// The cached accumulation image at this size, made anew if the size changed.
    private func texture(_ cached: inout MTLTexture?, _ width: Int, _ height: Int) -> MTLTexture {
        let width = max(width, 1), height = max(height, 1)
        if let texture = cached, texture.width == width, texture.height == height { return texture }
        let texture = renderer.makeAccumulation(width: width, height: height)
        cached = texture
        return texture
    }
}
