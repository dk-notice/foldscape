import CoreGraphics
import MetalKit
import os

/// Draws into the window, refining the picture over time. Once per frame the view calls
/// `draw(in:)`, which takes a snapshot of the scene and the viewing choices.
///
/// - Anything changed since the last frame (scene, debug view, window size): throw the
///   accumulated samples away and start again with the quick preview. Post settings are the
///   exception, like the screen's HDR headroom: they only change the present pass, so they
///   never restart (`presentAgain`).
/// - Preview: the shaded view at half the resolution in each direction (a quarter of the
///   pixels, so about four times the frame rate), or smaller when that's too slow for the
///   Target fps, or at the size the preview resolution fixes (`PreviewSize`), stretched to fill
///   the window. While the camera or a slider keeps moving, every frame is a fresh one-sample
///   preview.
/// - Refine: once nothing has changed for `stillDelay`, start again at full resolution and
///   add one sample per frame. Once the sample target is reached it stops drawing, the
///   window keeps showing the last frame, and the GPU rests.
///
/// The debug views skip the preview: they're one cheap sample, sharp at once. The Motion view
/// draws once more when the camera has been still for `stillDelay`, so it goes back to gray.
///
/// A frame the GPU failed to draw leaves unknown contents in the accumulated sum, so the picture
/// starts again, up to `maxRetries` times for one picture.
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
    private weak var view: MTKView?
    /// Hand the renderer a copy of the current scene each frame. The renderer only ever
    /// reads it; edits happen in the UI, so data flows one way.
    private let sceneSnapshot: () -> SceneModel
    private let optionsSnapshot: () -> ViewportOptions
    private let finalRenderRunningSnapshot: () -> Bool
    private let isPlayingSnapshot: () -> Bool
    private let progress: RenderProgress
    private let driverReadout: DriverReadout?

    /// Pixels per preview pixel along each axis: 2, or smaller to keep up (step 18b). 2 measured
    /// about 10 ms a frame in a large window where full resolution took about 40 (step 5; docs/features/rendering.md).
    private var previewSize = PreviewSize()
    private var lastPreviewResolution = PreviewResolution.auto
    private var lastPreviewFrameRateFloor = PreviewFrameRateFloor.fps60
    /// Step 18a's automatic orbit, when the launch asked for one (`OrbitBenchmarkRequest`).
    private let benchmark: OrbitBenchmark?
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
    private var fullBeamDepth: MTLTexture?
    private var previewBeamDepth: MTLTexture?
    private var fullBeamValid = false
    private var sampleCount = 0
    /// Frames committed whose GPU work hasn't finished. One at a time by default: a heavy scene
    /// takes ~90 ms a sample, and with the usual three frames queued, the first preview after a
    /// change would wait behind a quarter of a second of stale samples. Two at a time measured
    /// faster on the default scene only, with the picture a frame further behind the mouse (18a).
    private(set) var frameInFlight = false

    /// The camera of the last frame drawn, for the motion guide (kept here, never in the model).
    private var previousCamera: OrbitCamera?
    /// True when the last frame drawn was the Motion view with the camera moving: it shows a
    /// movement that is over once the camera is still, so it needs one more frame.
    private var showsPastMotion = false

    /// Frames of the present picture (`lastInputs`) the GPU failed to draw.
    private var failedFrames = 0
    /// Enough to get past a passing GPU fault (another app's crash resets the GPU for everyone);
    /// a scene that fails every time must not restart for ever.
    static let maxRetries = 3
    private var hasGivenUp: Bool { failedFrames > Self.maxRetries }
    private static let log = Logger(subsystem: "io.github.dk-notice.Foldscape", category: "viewport")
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
            denoiser = Denoiser(device: renderer.device, inputWidth: input.width, inputHeight: input.height,
                                outputWidth: width, outputHeight: height)
            return denoiser
        }
        mutating func release() {
            denoiser = nil
            sizes = []
            isNew = false
        }
    }

    init(view: MTKView,
         renderer: Renderer,
         progress: RenderProgress,
         driverReadout: DriverReadout? = nil,
         sceneSnapshot: @escaping () -> SceneModel,
         optionsSnapshot: @escaping () -> ViewportOptions,
         finalRenderRunningSnapshot: @escaping () -> Bool,
         isPlayingSnapshot: @escaping () -> Bool = { false },
         benchmark: OrbitBenchmark? = nil) {
        self.renderer = renderer
        self.view = view
        self.progress = progress
        self.driverReadout = driverReadout
        self.sceneSnapshot = sceneSnapshot
        self.optionsSnapshot = optionsSnapshot
        self.finalRenderRunningSnapshot = finalRenderRunningSnapshot
        self.isPlayingSnapshot = isPlayingSnapshot
        self.benchmark = benchmark

        view.device = renderer.device
        view.colorPixelFormat = Renderer.windowPixelFormat
        // Linear light with sRGB's colours, extended past 1 for HDR: what the present pass writes.
        // Tagging it lets macOS convert to the screen's colours (a P3 screen shows sRGB red as
        // sRGB red, as saved images look in Preview).
        view.colorspace = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)
        // A compute kernel writes into the drawable directly, which needs it to be
        // an ordinary writable texture rather than a display-only one.
        view.framebufferOnly = false
        // MTKView's default is 60. A preview frame that misses a refresh waits for the next one,
        // so at 60 Hz a 19 ms frame shows for two refreshes (30 fps); at 120 Hz for three of 8.3 ms
        // (40 fps). A screen slower than this simply runs at its own rate.
        view.preferredFramesPerSecond = 120
        super.init()
        view.delegate = self
        driverReadout?.refresh = { [weak self] in
            guard let self else { return }
            histogramIsDue = true
            // A frame that is writing the image reports when it is done. Counting now would read
            // half a picture, and by clearing `histogramIsDue` cancel that report: the wrong
            // histogram then stayed up until the next change (the Color tab opened a fifth of a
            // second after a preset was loaded, 2026-12-30).
            if !driverWriteInFlight { reportHistogram(settled: true) }
        }
    }

    // The size is part of `Inputs`, so draw(in:) notices a resize by itself; wake the view if paused.
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        view.isPaused = false
    }

    /// Told the scene each frame is drawn from, and the lens distortion its picture is shown
    /// with, at the start of the frame: for what the window draws over the picture and must
    /// move with it (the Light Guide, step 83). A report, like `progress`: nothing comes back.
    var onSceneDrawn: ((SceneModel, _ lensDistortion: Double) -> Void)?

    func draw(in view: MTKView) {
        // Post settings and the screen's HDR headroom only change the present pass, so they're
        // kept out of `Inputs`: changing them never restarts the picture. The next present picks
        // them up, or, once nothing else is being drawn, `presentAgain`.
        let now = CACurrentMediaTime()
        var scene = sceneSnapshot()
        let options = optionsSnapshot()
        let debugView = options.debugView
        let denoise = options.denoise
        let previewResolution = options.previewResolution
        // The drawable is measured in pixels, so on a Retina screen this is twice
        // the window's size in points. Using it keeps the image sharp.
        let width = Int(view.drawableSize.width)
        let height = Int(view.drawableSize.height)
        let previewPixels = previewSize.pixelSize(width: width, height: height,
                                                  resolution: previewResolution)
        let look = Look(post: scene.post, headroom: headroom(of: view),
                        highlight: bandHighlight(of: scene.material, stop: options.highlightedStop))
        scene.post = Post()
        guard width > 0, height > 0 else { return }
        // Before the wait for a kernel: the window's overlay follows the scene even while the
        // picture is still the last shape's. Only the Shaded view is bent (`presentImage`).
        onSceneDrawn?(scene, debugView == .shaded ? look.post.lensDistortion : 0)
        // Asked before the benchmark turns the camera: its clock starts with its first frame,
        // and ran through the compile (a run after a shader change measured part of its time
        // with no frames, or none at all: 0 fps).
        guard kernelsAreReady(for: scene.fractal, debugView: debugView, look: look, in: view, at: now) else { return }
        // Update benchmark metadata before `camera(_:at:)` evaluates warm-up settle so a scale
        // step that landed on the previous frame always extends warm-up instead of counting as
        // a change inside the measurement window.
        if let benchmark, debugView == .shaded {
            let effectivePreviewScale: Double = switch previewResolution {
            case .auto: previewSize.scale
            case .full: 1.0
            case .p720, .p540, .p360, .p180:
                Double(max(height, 1)) / Double(max(previewPixels.height, 1))
            }
            benchmark.recordFrameMetadata(
                OrbitBenchmark.Metadata(
                    drawableSize: SIMD2(width, height),
                    previewResolution: previewResolution,
                    denoise: denoise,
                    previewScale: effectivePreviewScale
                ),
                at: now
            )
        }
        if let benchmark { scene.camera = benchmark.camera(scene.camera, at: now) }
        let inputs = Inputs(scene: scene, debugView: debugView, denoise: denoise,
                            width: width, height: height)
        if inputs != lastInputs {
            if let lastInputs, inputs.changedMoreThanCamera(since: lastInputs) { previewHistoryIsValid = false }
            lastInputs = inputs
            lastChange = now
            failedFrames = 0
            restart(preview: inputs.debugView == .shaded)
        } else if (isPreview || showsPastMotion) && now - lastChange >= Self.stillDelay {
            restart(preview: false)
        }

        // The debug views have no noise to average away: one sample is the finished picture.
        // The preview keeps refining (cheaply) until the full-resolution restart.
        // While a final render runs, the window stops where its picture is already clean
        // (the denoiser has faded out) and leaves the rest of the GPU to the render. Raising
        // the target afterwards carries on from here: the target isn't part of `Inputs`.
        let target = effectiveTarget(for: inputs.debugView)
        let previewFrameRateFloor = options.previewFrameRateFloor
        if previewResolution != lastPreviewResolution || previewFrameRateFloor != lastPreviewFrameRateFloor {
            lastPreviewResolution = previewResolution
            lastPreviewFrameRateFloor = previewFrameRateFloor
            previewSize.clearSamples()
        }
        progress.report(samples: sampleCount, target: target, isPreview: isPreview,
                        pixelSize: SIMD2(inputs.width, inputs.height), previewScale: previewSize.scale,
                        previewResolution: previewResolution)
        guard !frameInFlight else { return }
        guard !hasGivenUp else {
            notifySampleWaitersIfReady()
            if !isPlayingSnapshot(), benchmark == nil { view.isPaused = true }  // until something changes
            return
        }
        guard isPreview || sampleCount < target else {
            if let presented = lastPresented, presented.look != look {
                // Only pause once the new look is actually presented; if a drawable was
                // transiently unavailable, stay awake so the next tick presents it.
                presentAgain(look, in: view)
            } else {
                notifySampleWaitersIfReady()
                if !isPlayingSnapshot(), benchmark == nil, !showsPastMotion {
                    // Converged and nothing left to present: pause the display link so the main thread
                    // doesn't wake 120×/s while idle. Any scene, view, drag, resize or screen change wakes it.
                    view.isPaused = true
                }
            }
            return
        }

        let accumulation = isPreview
            ? texture(&previewAccumulation, previewPixels.width, previewPixels.height)
            : texture(&fullAccumulation, inputs.width, inputs.height)
        // Two command buffers: the sample pass goes to the GPU as soon as it's encoded, and the
        // denoiser and present pass are encoded while it runs. Encoding MetalFX's denoiser takes
        // 1.5–2.3 ms of CPU, which otherwise sat in front of the GPU's work every frame (18b).
        guard let drawable = view.currentDrawable,
              drawable.texture.width == inputs.width, drawable.texture.height == inputs.height,
              let samplePass = renderer.commandQueue.makeCommandBuffer(),
              let commandBuffer = renderer.commandQueue.makeCommandBuffer()
        else { return }
        let denoises = inputs.denoise && inputs.debugView == .shaded
        if !denoises {
            // Release denoiser VRAM immediately when Denoise is off or in debug views.
            self.previewDenoiser.release()
            self.stillDenoiser.release()
        }
        let previewDenoiser: Denoiser? = {
            guard isPreview && denoises else { return nil }
            let output = PreviewSize.denoiserOutputSize(
                inputWidth: accumulation.width,
                inputHeight: accumulation.height,
                viewportWidth: inputs.width,
                viewportHeight: inputs.height
            )
            return self.previewDenoiser.denoiser(renderer, from: accumulation,
                                                 toWidth: output.width, height: output.height)
        }()
        let activeBeamDepth: MTLTexture?
        if renderer.canUseBeamPrepass(scene: inputs.scene, debugView: inputs.debugView,
                                      width: accumulation.width, height: accumulation.height) {
            // The preview's prepass is redone every frame; the full-resolution one once per restart.
            let tex = isPreview
                ? beamTexture(&previewBeamDepth, accumulation.width, accumulation.height)
                : beamTexture(&fullBeamDepth, accumulation.width, accumulation.height)
            if let tex, isPreview || !fullBeamValid {
                renderer.encodeBeamPrepass(into: tex, width: accumulation.width, height: accumulation.height,
                                           on: samplePass, scene: inputs.scene)
                if !isPreview { fullBeamValid = true }
            }
            activeBeamDepth = tex
        } else {
            activeBeamDepth = nil
        }
        // The gradient driver image, written with the picture's first sample (every frame of a
        // moving preview) and kept beside its accumulation until the next restart. In the
        // Material Mask view too: its band bar is worked with Show mask on.
        let driver = inputs.debugView == .shaded || inputs.debugView == .mask
            ? (isPreview ? driverImage(&previewDriver, like: accumulation) : driverImage(&fullDriver, like: accumulation))
            : nil
        var presented = Presented(accumulation: accumulation, sampleCount: sampleCount + 1,
                                  debugView: inputs.debugView, look: look,
                                  focusRatio: Float(inputs.scene.lens.focus),
                                  driver: driver, material: inputs.scene.material)
        if let previewDenoiser {
            // A fresh one-sample frame every time: the denoiser does the averaging.
            let jitter = Denoiser.jitter(frame: frameCounter)
            renderer.encodeSample(into: accumulation, sampleIndex: 0, on: samplePass,
                                  scene: inputs.scene, debugView: inputs.debugView, randomOffset: frameCounter,
                                  jitter: jitter, guides: previewDenoiser.guides, previousCamera: previousCamera,
                                  beamDepth: activeBeamDepth, driver: driver?.texture)
            histogramIsDue = true
            driverWriteInFlight = driver != nil
            samplePass.commit()
            previewDenoiser.encode(colour: accumulation, sampleCount: 1, camera: inputs.scene.camera, jitter: jitter,
                                   resetHistory: !previewHistoryIsValid || self.previewDenoiser.isNew,
                                   exposureScale: Float(look.post.exposureScale), on: commandBuffer)
            presented.sampleCount = 1
            presented.denoised = previewDenoiser.output
            previewHistoryIsValid = true
            sampleCount = 0  // each frame stands alone; the count below makes it 1
        } else {
            let weight = Self.denoisedWeight(samples: sampleCount + 1)
            let stillDenoiser = !isPreview && denoises && weight > 0
                ? self.stillDenoiser.denoiser(renderer, from: accumulation, toWidth: inputs.width, height: inputs.height)
                : nil
            if !isPreview && weight == 0 {
                // Past 128 samples the still denoiser has faded out completely: free its full-res VRAM.
                self.stillDenoiser.release()
            }
            // The camera is still while refining, so the guides have no motion; written once.
            let writesGuides = stillDenoiser != nil && sampleCount == 0
            renderer.encodeSample(into: accumulation, sampleIndex: sampleCount, on: samplePass,
                                  scene: inputs.scene, debugView: inputs.debugView,
                                  guides: writesGuides ? stillDenoiser?.guides : nil,
                                  previousCamera: writesGuides ? nil : previousCamera,
                                  beamDepth: activeBeamDepth, driver: sampleCount == 0 ? driver?.texture : nil)
            if sampleCount == 0 {
                histogramIsDue = true
                driverWriteInFlight = driver != nil
            }
            samplePass.commit()
            if let stillDenoiser {
                stillDenoiser.encode(colour: accumulation, sampleCount: sampleCount + 1, camera: inputs.scene.camera,
                                     jitter: SIMD2(0.5, 0.5), resetHistory: sampleCount == 0,
                                     exposureScale: Float(look.post.exposureScale), on: commandBuffer)
                presented.denoised = stillDenoiser.output
                presented.denoisedSampleCount = 1
                presented.denoisedWeight = weight
            }
            previewHistoryIsValid = false  // the preview denoiser missed this frame
        }
        encodePresent(presented, into: drawable.texture, on: commandBuffer)
        showsPastMotion = inputs.debugView == .motion && previousCamera != nil && previousCamera != inputs.scene.camera
        previousCamera = inputs.scene.camera
        frameCounter += 1
        sampleCount += 1
        let adaptiveBudget = previewResolution == .auto ? previewFrameRateFloor.budgetMilliseconds : nil
        commit(commandBuffer, drawable, after: samplePass, startedAt: now,
               recordingTimeFor: isPreview ? .preview(scale: previewSize.scale, adaptiveBudget: adaptiveBudget) : .refine)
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
        var focusRatio: Float = 1
        /// The gradient driver image of this picture (the Shaded and Material Mask views only),
        /// and the material whose mapping turns its values into places along the gradient ramp.
        var driver: DriverImage?
        var material = Material()
    }
    private var lastPresented: Presented?

    // MARK: The gradient driver image (step 70b-2)

    private var fullDriver: DriverImage?
    private var previewDriver: DriverImage?
    /// True from a frame that writes the driver image until its histogram has been reported.
    private var histogramIsDue = false
    /// True while a frame on the GPU is writing the driver image: nothing reads it until then.
    private var driverWriteInFlight = false
    /// The last band highlight built, and what it was built from: the table is 1024 ramp
    /// samples, not worth building again every frame a pointer rests on a stop.
    private var lastHighlight: (material: Material, stop: Int, highlight: BandHighlight?)?

    /// The cached driver image at `accumulation`'s size, made anew if the size changed (the
    /// accumulation is then new as well, and the next sample is the first, which writes it).
    private func driverImage(_ cached: inout DriverImage?, like accumulation: MTLTexture) -> DriverImage? {
        if let image = cached, image.texture.width == accumulation.width,
           image.texture.height == accumulation.height { return image }
        cached = DriverImage(device: renderer.device, width: accumulation.width, height: accumulation.height)
        return cached
    }

    private func bandHighlight(of material: Material, stop: Int?) -> BandHighlight? {
        guard let stop else { return nil }
        if let last = lastHighlight, last.stop == stop, last.material == material { return last.highlight }
        let highlight = BandHighlight(material: material, stop: stop)
        lastHighlight = (material, stop, highlight)
        return highlight
    }

    /// The driver image of the picture on screen, with what its readers need beside it. Kept
    /// apart from `lastPresented`, which a restart clears at once: the screen goes on showing
    /// the last picture until the next frame is drawn, often a frame or two later, and the
    /// histogram and the eyedropper must go on answering for it. Nil outside the Shaded and
    /// Material Mask views. `isShaded`: the gradient ramp's readers answer for the Shaded view
    /// only, as before the mask's band bar (step 70e-2) had the image written in its view too:
    /// a click on the black-and-white mask must not add a gradient stop.
    private var shownDriver: (image: DriverImage, material: Material, lensDistortion: Double, isShaded: Bool)?
    /// `shownDriver` as it was before the frame now on the GPU was encoded: what the readers
    /// go back to if that frame fails (`frameFailed`). One frame is out at a time.
    private var driverShownBefore: (image: DriverImage, material: Material, lensDistortion: Double, isShaded: Bool)?
    /// The span the mask's histogram was last counted along, and for which pattern. A moving
    /// picture keeps it, so the band bar's ends hold still under a drag; a settled one fits anew.
    private var maskSpan: (source: Material.GradientSource, span: ClosedRange<Double>)?

    /// Reports the histogram of the picture on screen, if a view shows one. `settled` false: a
    /// moving preview, reported only now and then. A frame on the GPU may be writing the image
    /// meanwhile (a preview's, every frame): a pixel read is then the last picture's or the next
    /// one's, and a histogram of a mix of the two is replaced a moment later.
    private func reportHistogram(settled: Bool) {
        guard let driverReadout else { return }
        guard let shown = shownDriver else {
            // A debug view, or no picture yet: nothing to count, and the last histogram is stale.
            histogramIsDue = false
            if driverReadout.isWanted || driverReadout.maskIsWanted { driverReadout.report(nil, mask: nil) }
            return
        }
        guard driverReadout.accepts(settled: settled) else { return }
        histogramIsDue = false
        let samples = shown.image.spreadSamples()
        var histogram = driverReadout.histogram
        if driverReadout.isWanted {
            histogram = shown.isShaded
                ? DriverHistogram(samples: samples.lazy.map { SIMD2($0.x, $0.y) }, material: shown.material)
                : nil
        }
        var mask = driverReadout.maskHistogram
        if driverReadout.maskIsWanted {
            if let source = shown.material.mask.source {
                let kept = !settled && maskSpan?.source == source ? maskSpan?.span : nil
                let counted = MaskHistogram(samples: samples, source: source, span: kept)
                maskSpan = (source, counted.span)
                mask = counted
            } else {
                mask = nil
            }
        }
        driverReadout.report(histogram, mask: mask)
    }

    /// The gradient driver's raw value in the picture on screen at an image point (0…1 across
    /// and down, as the window shows it). A frame on the GPU may be writing the image meanwhile:
    /// each pixel read is then the last picture's or the next one's, either a fair answer.
    /// Nil where the gradient colours nothing: the sky, the ground, a debug view, no picture yet.
    func driverValue(atImageX x: Double, y: Double) -> Double? {
        guard let shown = shownDriver, shown.isShaded else { return nil }
        // The present pass bends the picture for lens distortion; the image is read where it reads.
        let aspect = Double(shown.image.texture.width) / Double(max(shown.image.texture.height, 1))
        let at = Self.distorted(SIMD2(x, y), aspect: aspect, amount: shown.lensDistortion)
        return shown.image.value(atX: at.x, y: at.y).map(Double.init)
    }

    /// The Material Mask's pattern value in the picture on screen at an image point, read as
    /// `driverValue(atImageX:y:)` reads the gradient's. Nil off the fractal or with the mask off.
    func maskValue(atImageX x: Double, y: Double) -> Double? {
        guard let shown = shownDriver, shown.material.mask.isEnabled else { return nil }
        let aspect = Double(shown.image.texture.width) / Double(max(shown.image.texture.height, 1))
        let at = Self.distorted(SIMD2(x, y), aspect: aspect, amount: shown.lensDistortion)
        return shown.image.maskValue(atX: at.x, y: at.y).map(Double.init)
    }

    /// `distortUV()` in Present.metal: where the present pass reads the picture for a point of the output.
    nonisolated static func distorted(_ position: SIMD2<Double>, aspect: Double, amount k: Double) -> SIMD2<Double> {
        guard abs(k) >= 1e-6 else { return position }
        let fromCentre = position - 0.5
        let d = fromCentre * SIMD2(aspect, 1)
        let rMax2 = max(0.25 * (aspect * aspect + 1), 1e-6)
        let rNorm2 = (d.x * d.x + d.y * d.y) / rMax2
        let radial = k > 0 ? (1 + k * rNorm2) / (1 + k) : 1 / (1 - k * rNorm2)
        let bent = SIMD2(repeating: 0.5) + fromCentre * radial
        return SIMD2(min(max(bent.x, 0), 1), min(max(bent.y, 0), 1))
    }

    private func encodePresent(_ presented: Presented, into output: MTLTexture, on commandBuffer: MTLCommandBuffer) {
        renderer.encodePresent(from: presented.accumulation, sampleCount: presented.sampleCount, into: output,
                               on: commandBuffer, debugView: presented.debugView, post: presented.look.post,
                               headroom: presented.look.headroom, denoised: presented.denoised, denoisedSampleCount: presented.denoisedSampleCount,
                               denoisedWeight: presented.denoisedWeight, focusRatio: presented.focusRatio,
                               driver: presented.driver?.texture, highlight: presented.look.highlight)
        lastPresented = presented
        // Only the Shaded view is bent for lens distortion (`presentImage`): a pointer over the
        // Material Mask view reads the image where it points.
        let isShaded = presented.debugView == .shaded
        let bend = isShaded ? presented.look.post.lensDistortion : 0
        driverShownBefore = shownDriver
        shownDriver = presented.driver.map { ($0, presented.material, bend, isShaded) }
    }

    /// How the samples are shown: the post settings and the screen's HDR headroom.
    private struct Look: Equatable {
        var post: Post
        var headroom: Float
        /// The gradient stop lit up on the fractal, if any (step 70b-2).
        var highlight: BandHighlight?
    }

    /// How much brighter than white the window's screen can show right now, if HDR is on.
    /// macOS only grants headroom to windows that ask for it, and changes it as the screen's
    /// brightness changes (a brighter backlight leaves less room above white), so it's read
    /// every frame. Capped at `maxHeadroom`: past about 4× a highlight glares rather than glows.
    private func headroom(of view: MTKView) -> Float {
        let hdr = optionsSnapshot().hdr
        if let layer = view.layer as? CAMetalLayer, layer.wantsExtendedDynamicRangeContent != hdr {
            layer.wantsExtendedDynamicRangeContent = hdr
        }
        guard hdr, let screen = view.window?.screen else { return 1 }
        return min(Float(screen.maximumExtendedDynamicRangeColorComponentValue), Self.maxHeadroom)
    }
    nonisolated static let maxHeadroom: Float = 4

    /// The picture is finished (or resting at its target) but the look changed: run
    /// only the present pass again on the samples already gathered. Nothing is lost, and it
    /// costs a fraction of a millisecond, so a post slider follows the mouse at full speed.
    /// Returns true if a new frame was submitted.
    @discardableResult
    private func presentAgain(_ look: Look, in view: MTKView) -> Bool {
        guard var presented = lastPresented, presented.look != look,
              let drawable = view.currentDrawable,
              drawable.texture.width == lastInputs?.width, drawable.texture.height == lastInputs?.height,
              let commandBuffer = renderer.commandQueue.makeCommandBuffer()
        else { return false }
        presented.look = look
        encodePresent(presented, into: drawable.texture, on: commandBuffer)
        commit(commandBuffer, drawable, recordingTimeFor: nil)
        return true
    }

    /// What a frame drew, for its GPU time: the readout, the benchmark and `previewSize`.
    private enum Timed {
        case preview(scale: Double, adaptiveBudget: Double?)
        case refine
    }

    /// Presents and commits, one frame at a time. `samplePass`: the frame's first command buffer,
    /// already committed, if it has one, for the GPU time. `startedAt`: when `draw` began, for
    /// the whole frame's time (CPU and GPU, on the same clock as the GPU's times).
    /// `recordingTimeFor`: what the frame drew; nil for a frame that drew no sample.
    private func commit(_ commandBuffer: MTLCommandBuffer, _ drawable: CAMetalDrawable,
                        after samplePass: MTLCommandBuffer? = nil, startedAt: CFTimeInterval = 0,
                        recordingTimeFor timed: Timed?) {
        // The handler runs on a Metal thread once the GPU is done; the report lives on the main thread.
        frameInFlight = true
        // Its times are read only once the frame's last buffer has finished: by then the GPU is
        // done with it, and nothing else touches it.
        nonisolated(unsafe) let first = samplePass
        commandBuffer.addCompletedHandler { @Sendable [weak self, progress, benchmark] buffer in
            let failed = buffer.status == .error || first?.status == .error
            let failure = failed ? (first?.error ?? buffer.error)?.localizedDescription ?? "unknown error" : nil
            let start = first?.gpuStartTime ?? buffer.gpuStartTime
            let end = buffer.gpuEndTime
            let validTiming = !failed && start > 0 && end >= start
            let milliseconds = validTiming ? (end - start) * 1000 : 0
            let sampleStart = first?.gpuStartTime ?? 0
            let sampleEnd = first?.gpuEndTime ?? 0
            let sampleMilliseconds: Double? = !failed && first != nil && sampleStart > 0 && sampleEnd >= sampleStart
                ? (sampleEnd - sampleStart) * 1000
                : nil
            let tailStart = buffer.gpuStartTime
            let tailEnd = buffer.gpuEndTime
            let denoisePresentMilliseconds: Double? = !failed && tailStart > 0 && tailEnd >= tailStart
                ? (tailEnd - tailStart) * 1000
                : nil
            let frameMilliseconds = validTiming && startedAt > 0 ? max((end - startedAt) * 1000, 0) : 0
            Task { @MainActor in
                self?.frameInFlight = false
                let wroteDriver = self?.driverWriteInFlight ?? false
                self?.driverWriteInFlight = false
                // One value for both uses below: a failure the tests' hook simulated was handled
                // as one, then its histogram reported all the same.
                let frameFailure = failure ?? self?.simulatedFailure?()
                if let frameFailure { self?.frameFailed(frameFailure, wroteDriver: wroteDriver) }
                self?.notifySampleWaitersIfReady()
                if frameFailure == nil, let self, self.histogramIsDue { self.reportHistogram(settled: !self.isPreview) }
                self?.onFrameCompleted?()
                guard validTiming else { return }
                switch timed {
                case .preview(let scale, let adaptiveBudget):
                    progress.recordGPUTime(milliseconds: milliseconds, isPreview: true)
                    benchmark?.recordGPUTime(milliseconds: milliseconds,
                                             sampleMilliseconds: sampleMilliseconds,
                                             denoisePresentMilliseconds: denoisePresentMilliseconds)
                    if let adaptiveBudget {
                        self?.previewSize.record(frameMilliseconds: frameMilliseconds, gpuMilliseconds: milliseconds,
                                                 scale: scale, budgetMilliseconds: adaptiveBudget)
                    }
                case .refine:
                    progress.recordGPUTime(milliseconds: milliseconds, isPreview: false)
                case nil:
                    break
                }
            }
        }
        if case .preview = timed {
            drawable.addPresentedHandler { @Sendable [progress, benchmark] drawable in
                // 0 if the frame was dropped, never shown; and for most frames of a very slow
                // picture that were shown (seen at 212 and 315 ms a frame, not at 58 ms), which
                // only the benchmark sorts out (the key shows milliseconds, not a rate, for
                // frames that slow).
                let time = drawable.presentedTime
                let noticedAt = CACurrentMediaTime()
                guard time > 0 || benchmark != nil else { return }
                Task { @MainActor in
                    guard time > 0 else {
                        benchmark?.recordPresentedWithoutTime(noticedAt: noticedAt)
                        return
                    }
                    progress.recordPreviewPresented(at: time)
                    benchmark?.recordPresented(at: time)
                }
            }
        }
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    /// The kernels the window is waiting for a background compile of, and since when.
    private var preparing: (key: PipelineKey, beam: Bool, since: CFTimeInterval)?
    /// How long a compile may take before the key says so: one answered by the binary archive
    /// or macOS's shader cache is over in a few frames, and a notice would only flash.
    private static let preparingNoticeDelay: CFTimeInterval = 0.25

    /// Whether the kernels that draw `fractal` are compiled. If not, they are compiled off the main
    /// thread (seconds for a combination of options no build has made before: a compile here used
    /// to hang the app that long) and the last picture stays up meanwhile: nothing is restarted
    /// until the frame that can draw the new shape.
    private func kernelsAreReady(for fractal: Fractal, debugView: DebugView, look: Look,
                                 in view: MTKView, at now: CFTimeInterval) -> Bool {
        // The beam prepass only runs in the shaded view (`Renderer.canUseBeamPrepass`).
        let beam = debugView == .shaded
        if renderer.hasWindowKernels(for: fractal, shaded: beam) {
            preparing = nil
            progress.reportPreparingShader(false)
            return true
        }
        let key = PipelineKey(for: fractal)
        if preparing?.key != key || preparing?.beam != beam {
            preparing = (key, beam, now)
            Task { [weak self, renderer] in
                await renderer.ensurePipeline(for: fractal, beam: beam, urgent: true)
                self?.view?.isPaused = false  // draw it, if nothing else has woken the view since
            }
        }
        if let preparing, now - preparing.since >= Self.preparingNoticeDelay {
            progress.reportPreparingShader(true)
        }
        // Post settings still follow on the picture that stays up.
        if !frameInFlight, let presented = lastPresented, presented.look != look { presentAgain(look, in: view) }
        return false
    }

    /// The GPU didn't finish a frame that `draw` had already counted: whatever the samples hold now
    /// is not a sum of `sampleCount` samples, so start the picture again (or give it up).
    /// `wroteDriver`: the frame was one that writes the gradient driver image.
    private func frameFailed(_ reason: String, wroteDriver: Bool) {
        failedFrames += 1
        // The frame's image is not a picture to count or to read under the pointer
        // (`shownDriver` was set when it was encoded, before its outcome was known): the
        // readers go back to the image they had. Unless this frame wrote that very image (a
        // retry of the same picture does): then there is none, until a frame is drawn. It
        // showed once a picture was given up: the Color tab opened then counted the failed
        // frame's image.
        // A frame of a view with no image to read (a debug view) leaves none: the Shaded
        // picture shown before it is not this view's.
        if shownDriver == nil || (wroteDriver && driverShownBefore?.image.texture === shownDriver?.image.texture) {
            shownDriver = nil
        } else {
            shownDriver = driverShownBefore
        }
        driverShownBefore = nil
        Self.log.error("The GPU failed to draw a frame (\(self.failedFrames) for this picture): \(reason, privacy: .public)")
        restart(preview: isPreview)
        previewHistoryIsValid = false
        view?.isPaused = false
    }

    private func restart(preview: Bool) {
        isPreview = preview
        sampleCount = 0
        lastPresented = nil
        fullBeamValid = false
    }

    /// How much of the still picture is the denoised image after `samples` samples; the rest
    /// is the raw average. All denoised at 1 sample (matching the preview), half at about 11,
    /// none from 128, after which the denoiser no longer runs.
    /// Why fade at all: the denoiser smooths away fine detail along with the noise, so its
    /// error against a clean render levels off, while the raw average's keeps falling. Measured
    /// (step 6; docs/features/rendering.md): raw is better from about 8 samples; the best blend falls roughly evenly
    /// with log₂(samples), from 0.8 at 1–2 samples to 0 at 128.
    static func denoisedWeight(samples: Int) -> Float {
        max(0, 1 - log2(Float(max(samples, 1))) / Float(fadeOutSamplesLog2))
    }
    private static let fadeOutSamplesLog2 = 7  // 128 samples
    static let samplesDuringFinalRender = 1 << fadeOutSamplesLog2

    /// The cached accumulation image at this size, made anew if the size changed.
    /// Resets `sampleCount` and `lastPresented` on reallocation so a preview scale or preset
    /// change mid-preview never accumulates onto uninitialized GPU memory.
    private func texture(_ cached: inout MTLTexture?, _ width: Int, _ height: Int) -> MTLTexture {
        let width = max(width, 1), height = max(height, 1)
        if let texture = cached, texture.width == width, texture.height == height { return texture }
        let texture = renderer.makeAccumulation(width: width, height: height)
        cached = texture
        sampleCount = 0
        lastPresented = nil
        return texture
    }

    /// Cached coarse beam-depth texture matching an accumulation texture of `width × height`.
    private func beamTexture(_ cached: inout MTLTexture?, _ width: Int, _ height: Int) -> MTLTexture? {
        let bw = Renderer.blockCount(width, blockSize: Renderer.beamBlockSize)
        let bh = Renderer.blockCount(height, blockSize: Renderer.beamBlockSize)
        if let texture = cached, texture.width == bw, texture.height == bh { return texture }
        let texture = renderer.makeBeamDepth(width: width, height: height)
        cached = texture
        return texture
    }

    // MARK: Control channel hooks (on-demand only; zero cost during normal frames)

    nonisolated struct SampleWaitResult: Sendable {
        var samples: Int
        var target: Int
        var pixelSize: SIMD2<Int>
    }

    nonisolated struct ControlFailure: Error, CustomStringConvertible, Sendable {
        let description: String
        init(_ description: String) { self.description = description }
    }

    private struct SampleWaiter {
        let id: UUID
        let requested: Int?
        let timeoutTask: Task<Void, Never>
        let continuation: CheckedContinuation<Result<SampleWaitResult, ControlFailure>, Never>
    }
    /// Test hook invoked on `@MainActor` right after a committed GPU frame clears `frameInFlight`
    /// and notifies any pending `sampleWaiters`.
    var onFrameCompleted: (() -> Void)?
    /// Test hook, asked as each frame completes: a reason makes that frame count as failed on the
    /// GPU, which can't be made to happen safely for real.
    var simulatedFailure: (() -> String?)?
    private var sampleWaiters: [SampleWaiter] = []

    isolated deinit {
        for waiter in sampleWaiters {
            waiter.timeoutTask.cancel()
            waiter.continuation.resume(returning: .failure(ControlFailure("viewport closed")))
        }
        sampleWaiters.removeAll()
    }

    /// Wakes the viewport and waits until full-resolution accumulation reaches `requested` samples
    /// (or the current target when `requested` is nil) for the *current* scene and view settings.
    func waitForSamples(_ requested: Int?, timeout: Duration) async -> Result<SampleWaitResult, ControlFailure> {
        guard let view else { return .failure(ControlFailure("viewport is not ready")) }
        let target = effectiveTarget(for: optionsSnapshot().debugView)
        if let requested, requested > target {
            return .failure(ControlFailure("requested \(requested) samples exceeds current target \(target) (raise samples first or omit count)"))
        }
        view.isPaused = false
        let needed = requested ?? target
        if hasGivenUp, let lastInputs, lastInputs == currentInputs(for: view) { return .failure(Self.gaveUp) }
        if !frameInFlight, let lastInputs, lastInputs == currentInputs(for: view), !isPreview, !showsPastMotion,
           sampleCount >= needed {
            return .success(SampleWaitResult(samples: sampleCount, target: target,
                                             pixelSize: SIMD2(lastInputs.width, lastInputs.height)))
        }
        let id = UUID()
        return await withCheckedContinuation { continuation in
            let timeoutTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: timeout)
                guard !Task.isCancelled, let self,
                      let index = self.sampleWaiters.firstIndex(where: { $0.id == id }) else { return }
                let waiter = self.sampleWaiters.remove(at: index)
                let currentTarget = self.effectiveTarget(for: self.optionsSnapshot().debugView)
                waiter.continuation.resume(returning: .failure(
                    ControlFailure("timed out after \(timeout) at \(self.sampleCount)/\(currentTarget) samples")
                ))
            }
            sampleWaiters.append(SampleWaiter(id: id, requested: requested,
                                              timeoutTask: timeoutTask, continuation: continuation))
        }
    }

    private static let gaveUp = ControlFailure("the GPU failed to draw this picture \(maxRetries + 1) times")

    private func notifySampleWaitersIfReady() {
        guard !sampleWaiters.isEmpty, !frameInFlight, let view, let lastInputs else { return }
        guard lastInputs == currentInputs(for: view) else { return }
        if hasGivenUp {
            let waiters = sampleWaiters
            sampleWaiters = []
            for waiter in waiters {
                waiter.timeoutTask.cancel()
                waiter.continuation.resume(returning: .failure(Self.gaveUp))
            }
            return
        }
        guard !isPreview, !showsPastMotion else { return }
        let target = effectiveTarget(for: lastInputs.debugView)
        var remaining: [SampleWaiter] = []
        for waiter in sampleWaiters {
            let needed = waiter.requested ?? target
            if sampleCount >= needed {
                waiter.timeoutTask.cancel()
                waiter.continuation.resume(returning: .success(
                    SampleWaitResult(samples: sampleCount, target: target,
                                     pixelSize: SIMD2(lastInputs.width, lastInputs.height))
                ))
            } else if sampleCount >= target, let requested = waiter.requested, requested > target {
                waiter.timeoutTask.cancel()
                waiter.continuation.resume(returning: .failure(
                    ControlFailure("target lowered to \(target) before reaching \(requested) samples")
                ))
            } else {
                remaining.append(waiter)
            }
        }
        sampleWaiters = remaining
    }

    private func currentInputs(for view: MTKView, scene: SceneModel? = nil) -> Inputs {
        var scene = scene ?? sceneSnapshot()
        scene.post = Post()
        let options = optionsSnapshot()
        return Inputs(scene: scene, debugView: options.debugView, denoise: options.denoise,
                      width: Int(view.drawableSize.width), height: Int(view.drawableSize.height))
    }

    private func effectiveTarget(for debugView: DebugView) -> Int {
        var target = debugView == .shaded ? max(optionsSnapshot().sampleTarget, 1) : 1
        if finalRenderRunningSnapshot() { target = min(target, Self.samplesDuringFinalRender) }
        return target
    }

    /// Runs the viewport's present pass once on demand into a shared 8-bit sRGB texture and writes
    /// a standard-range PNG of what is currently on screen (including debug views, denoised blend,
    /// and post-processing). Needs no Screen Recording permission and excludes overlapping windows,
    /// but requires the viewport to have drawn the current scene.
    func captureViewport(to url: URL) async throws -> SIMD2<Int> {
        guard let view else {
            throw ControlFailure("viewport is not ready")
        }
        guard let presented = lastPresented, let inputs = lastInputs else {
            throw ControlFailure("no frame drawn yet")
        }
        let scene = sceneSnapshot()
        guard inputs == currentInputs(for: view, scene: scene) else {
            throw ControlFailure("viewport hasn't drawn the current scene yet")
        }
        let folder = url.deletingLastPathComponent()
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDir), isDir.boolValue else {
            throw ControlFailure("folder does not exist: \(folder.path)")
        }
        let width = inputs.width, height = inputs.height
        guard let output = renderer.device.makeTexture2D(Renderer.pixelFormat, width: width, height: height,
                                                         usage: [.shaderWrite], storageMode: .shared),
              let commandBuffer = renderer.commandQueue.makeCommandBuffer() else {
            throw ControlFailure("couldn't allocate capture texture")
        }
        renderer.encodePresent(from: presented.accumulation, sampleCount: presented.sampleCount,
                               into: output, on: commandBuffer, debugView: presented.debugView,
                               post: scene.post, headroom: 1, denoised: presented.denoised,
                               denoisedSampleCount: presented.denoisedSampleCount,
                               denoisedWeight: presented.denoisedWeight, focusRatio: presented.focusRatio,
                               driver: presented.driver?.texture,
                               // Worked out now, like the Post beside it: the frame's own could
                               // be the stop lit a frame ago, or none.
                               highlight: bandHighlight(of: scene.material,
                                                        stop: optionsSnapshot().highlightedStop))
        let failedFramesBefore = failedFrames
        guard await commandBuffer.commitAndWait().error == nil else { throw ControlFailure("GPU present pass failed during capture") }
        // The frame captured may still have been on the GPU, and failed there meanwhile.
        guard failedFrames <= failedFramesBefore else { throw ControlFailure("the GPU failed to draw the frame being captured") }
        let layout = FinalImage.Layout(
            width: width, height: height, bitsPerComponent: 8, bytesPerPixel: 4,
            bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue,
            colourSpace: CGColorSpace.sRGB
        )
        let picture = FinalImage.Picture(texture: output, layout: layout)
        do {
            try await FinalImage.encode([picture], scene: scene, format: .png, to: url)
        } catch {
            throw ControlFailure("couldn't write PNG to \(url.path): \(error.localizedDescription)")
        }
        return SIMD2(width, height)
    }

    /// The light of the picture on screen for the Meter (step 80): the brightness of each
    /// pixel of a half-size copy, in linear light just before the tone curve, with the scene's
    /// Exposure and vignette in it. The present pass runs once more on the kept samples into a
    /// small image the CPU can read (`PresentOutputSceneLight`, half the picture's size, where
    /// each pixel is the average of four), so lens distortion and fringes are in it as shown.
    /// Two things are left out. The denoiser's picture: it is made for one Exposure and
    /// remembers earlier frames, so a reading with it in moved a few hundredths of a stop at
    /// every press (seen in the window at 32 samples, where it is 29 % of the picture); the raw
    /// average doubles exactly with each stop. And bloom: its own image is kept at the
    /// window's size, and making it again at this one would only be thrown away.
    ///
    /// Waits first, as `wait-samples` does, until the window has drawn a sample of the current
    /// scene at full size: a click right after a change would otherwise meter the picture before it.
    func meteredLight() async -> Result<[Float], ControlFailure> {
        guard optionsSnapshot().debugView == .shaded else {
            return .failure(ControlFailure("the Meter reads the Shaded view"))
        }
        if case .failure(let failure) = await waitForSamples(1, timeout: .seconds(10)) { return .failure(failure) }
        guard let presented = lastPresented, presented.debugView == .shaded else {
            return .failure(ControlFailure("no frame drawn yet"))
        }
        let width = max(presented.accumulation.width / 2, 1), height = max(presented.accumulation.height / 2, 1)
        guard let output = renderer.device.makeTexture2D(Renderer.accumulationPixelFormat, width: width, height: height,
                                                         usage: [.shaderWrite], storageMode: .shared),
              let commandBuffer = renderer.commandQueue.makeCommandBuffer() else {
            return .failure(ControlFailure("couldn't allocate the meter's texture"))
        }
        var post = sceneSnapshot().post
        post.bloom = 0
        renderer.encodePresent(from: presented.accumulation, sampleCount: presented.sampleCount,
                               into: output, on: commandBuffer, debugView: .shaded, post: post, headroom: 1,
                               mode: .sceneLight, focusRatio: presented.focusRatio)
        let failedFramesBefore = failedFrames
        guard await commandBuffer.commitAndWait().error == nil else {
            return .failure(ControlFailure("GPU present pass failed during metering"))
        }
        // The frame metered may still have been on the GPU, and failed there meanwhile.
        guard failedFrames <= failedFramesBefore else {
            return .failure(ControlFailure("the GPU failed to draw the frame being metered"))
        }
        var read = [Float](repeating: 0, count: width * height * 4)
        read.withUnsafeMutableBytes { bytes in
            output.getBytes(bytes.baseAddress!, bytesPerRow: width * 4 * MemoryLayout<Float>.stride,
                            from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        }
        let values = read
        // A million pixels or more: off the main thread, which draws the window.
        return .success(await Task.detached { ExposureMeter.brightnesses(rgba: values) }.value)
    }
}
