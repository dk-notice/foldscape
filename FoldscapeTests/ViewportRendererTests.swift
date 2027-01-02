import AppKit
import MetalKit
import Testing
@testable import Foldscape

/// The window's drawing (`ViewportRenderer`), driven frame by frame on an offscreen view: what it
/// does when the GPU fails, and when the camera stops in the Motion view.
@Suite(.tags(.gpu))
@MainActor
struct ViewportRendererTests {
    /// A viewport on an offscreen window that draws only when a test asks.
    final class Viewport {
        let view: MTKView
        let window: NSWindow
        private(set) var renderer: ViewportRenderer!
        var scene: SceneModel
        /// The gradient stop lit up on the fractal (`ViewportOptions.highlightedStop`).
        var highlightedStop: Int?
        let driverReadout = DriverReadout()

        /// `metal`: a renderer of its own for a test that needs kernels nothing has compiled yet.
        /// Without its kernel a frame only starts the compile: `compiled` below has it first.
        init(debugView: DebugView, metal: Renderer = ReferenceImageTests.renderer, width: Int = 64, height: Int = 48,
             sampleTarget: Int = 1, scene initialScene: SceneModel = SceneModel(),
             benchmark: OrbitBenchmark? = nil) {
            scene = initialScene
            let frame = NSRect(x: -2000, y: -2000, width: width, height: height)
            view = MTKView(frame: NSRect(origin: .zero, size: frame.size), device: metal.device)
            // Starts paused and drawn on request, so the display link sends no stream of frames
            // between the test's own. Not a promise of none: the renderer wakes the view itself (a
            // wait for samples, a failed frame), and a paused one can still draw a frame of its own
            // (seen 2027-01-02). A test that needs it quiet takes its delegate away for that
            // stretch, as `ViewportRendererControlTests`' stale-frame test does.
            view.isPaused = true
            view.enableSetNeedsDisplay = true
            view.autoResizeDrawable = false
            view.drawableSize = frame.size
            window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = view
            renderer = ViewportRenderer(
                view: view, renderer: metal, progress: RenderProgress(), driverReadout: driverReadout,
                sceneSnapshot: { [unowned self] in self.scene },
                optionsSnapshot: { [unowned self] in
                    ViewportOptions(debugView: debugView, sampleTarget: sampleTarget, denoise: false, hdr: false,
                                    previewResolution: .auto, previewFrameRateFloor: .fps60,
                                    highlightedStop: self.highlightedStop)
                },
                finalRenderRunningSnapshot: { false }, benchmark: benchmark)
        }

        /// A viewport whose kernel is compiled already, for a test that draws frames by hand: after
        /// a shader edit the compile can take longer than the test waits for its frame (seen in
        /// full runs, 2026-12-25).
        static func compiled(debugView: DebugView, width: Int = 64, height: Int = 48, sampleTarget: Int = 1,
                             scene: SceneModel = SceneModel()) async -> Viewport {
            await ReferenceImageTests.renderer.ensurePipeline(for: scene.fractal, beam: debugView == .shaded)
            return Viewport(debugView: debugView, width: width, height: height, sampleTarget: sampleTarget, scene: scene)
        }

        func close() {
            view.isPaused = true
            window.close()
        }

        /// Waits for the sample target while drawing like the display link does: on every tick,
        /// unless the viewport has paused itself.
        func drawUntilSettled() async -> Result<ViewportRenderer.SampleWaitResult, ViewportRenderer.ControlFailure> {
            var result: Result<ViewportRenderer.SampleWaitResult, ViewportRenderer.ControlFailure>?
            let wait = Task { result = await renderer.waitForSamples(nil, timeout: .seconds(30)) }
            await Task.yield()
            while result == nil {
                if !view.isPaused { renderer.draw(in: view) }
                try? await Task.sleep(for: .milliseconds(5))
            }
            await wait.value
            return result!
        }

        /// Draws one frame and waits until the GPU is done with it. Paused around it: awake, the
        /// view draws frames of its own. (Paused, it still can now and then: see `init`.)
        /// Asks again until a frame goes out: the view has no drawable to give now and then, and
        /// `draw` returns without drawing. Once one is on the GPU it only waits: another `draw`
        /// then would count as a tick with the camera still, which restarts the Motion view.
        /// Gives up after 30 s instead of hanging the run.
        func drawOneFrame() async {
            view.isPaused = true
            var done = false
            renderer.onFrameCompleted = { [unowned self] in
                renderer.onFrameCompleted = nil
                view.isPaused = true
                done = true
            }
            let deadline = ContinuousClock.now + .seconds(30)
            while !done, ContinuousClock.now < deadline {
                if !renderer.frameInFlight { renderer.draw(in: view) }
                try? await Task.sleep(for: .milliseconds(5))
            }
            #expect(done, "no frame was drawn in 30 s")
        }

        func picture() async throws -> PixelImage {
            let url = FileManager.default.temporaryDirectory.appending(path: "viewport-\(UUID().uuidString).png")
            defer { try? FileManager.default.removeItem(at: url) }
            _ = try await renderer.captureViewport(to: url)
            return try #require(PixelImage(contentsOf: url))
        }
    }

    /// A failed frame isn't counted: it is drawn again, and the picture ends up as if nothing had
    /// gone wrong.
    @Test func aFailedFrameIsDrawnAgain() async throws {
        let clean = await Viewport.compiled(debugView: .normals)
        defer { clean.close() }
        _ = try await clean.drawUntilSettled().get()
        // Made only now, with no wait before the hook is set: a new view may draw once by itself.
        let faulty = await Viewport.compiled(debugView: .normals)
        defer { faulty.close() }
        var completed = 0
        faulty.renderer.simulatedFailure = {
            completed += 1
            return completed == 1 ? "simulated" : nil
        }
        #expect(try await faulty.drawUntilSettled().get().samples == 1)
        #expect(completed == 2, "one sample is the whole picture here, so a second frame is the retry")
        let same = try await faulty.picture().bytes == clean.picture().bytes
        #expect(same)
    }

    @Test func aFailedFrameIsNotReportedAsDrawn() async {
        let viewport = await Viewport.compiled(debugView: .normals)
        defer { viewport.close() }
        viewport.renderer.simulatedFailure = { "simulated" }
        await viewport.drawOneFrame()
        let url = FileManager.default.temporaryDirectory.appending(path: "failed-\(UUID().uuidString).png")
        await #expect(throws: ViewportRenderer.ControlFailure.self) { try await viewport.renderer.captureViewport(to: url) }
    }

    /// A picture that fails every time is given up after a few tries, and whoever waits for it is
    /// told so; changing the scene tries again.
    @Test func aPictureThatAlwaysFailsIsGivenUp() async throws {
        let viewport = await Viewport.compiled(debugView: .normals)
        defer { viewport.close() }
        var failures = 0
        viewport.renderer.simulatedFailure = { failures += 1; return "simulated" }
        let result = await viewport.drawUntilSettled()
        #expect(throws: ViewportRenderer.ControlFailure.self) { try result.get() }
        for _ in 0..<5 { viewport.renderer.draw(in: viewport.view) }
        #expect(failures == ViewportRenderer.maxRetries + 1)
        #expect(viewport.view.isPaused)

        viewport.renderer.simulatedFailure = nil
        viewport.scene.fractal.scale = 2.1
        #expect(try await viewport.drawUntilSettled().get().samples == 1)
    }

    /// Bug fix (2026-12-24): turning on an option the window had no kernel for (Menger fold, say)
    /// compiled it on the main thread, and the app hung for seconds. The window now leaves the
    /// compile to the background, keeps the last picture until the kernel is there, then draws
    /// the new shape.
    @Test func aShapeThatNeedsANewKernelNeverCompilesOnTheMainThread() async throws {
        let metal = Renderer()  // its own: no kernel is compiled in it yet
        let viewport = Viewport(debugView: .normals, metal: metal)
        defer { viewport.close() }
        #expect(try await viewport.drawUntilSettled().get().samples == 1)
        let before = try await viewport.picture().bytes

        viewport.scene.fractal.mengerFold = true
        #expect(!metal.hasCachedPipeline(for: viewport.scene.fractal))
        viewport.renderer.draw(in: viewport.view)
        #expect(metal.compilesWhileEncoding == 0, "the frame that first needs the kernel must not compile it")
        #expect(!viewport.renderer.frameInFlight, "nothing is drawn over the last picture meanwhile")
        // The control channel isn't handed the old picture as the new scene's.
        await #expect(throws: ViewportRenderer.ControlFailure.self) { try await viewport.picture() }

        #expect(try await viewport.drawUntilSettled().get().samples == 1)
        #expect(metal.hasCachedPipeline(for: viewport.scene.fractal))
        #expect(metal.compilesWhileEncoding == 0)
        let changed = try await viewport.picture().bytes != before
        #expect(changed, "the Menger fold shows once its kernel is ready")
    }

    /// The frame-rate benchmark's clock starts with its first frame, so it must not be asked for
    /// one while the kernel compiles: a run after a shader change spent part of its measured
    /// time, or all of it, with nothing drawn (0 fps; outside review #9, 2026-12-31).
    @Test func theBenchmarkClockWaitsForTheKernel() async throws {
        let metal = Renderer()  // its own: no kernel is compiled in it yet
        let benchmark = OrbitBenchmark(seconds: 1)
        let viewport = Viewport(debugView: .normals, metal: metal, benchmark: benchmark)
        defer { viewport.close() }
        viewport.renderer.draw(in: viewport.view)
        try #require(!metal.hasCachedPipeline(for: viewport.scene.fractal))
        #expect(!benchmark.hasStarted, "the clock started while the kernel was still compiling")
        // One frame asked for with the kernel there starts it. Not `drawUntilSettled`: the
        // benchmark turns the camera each frame, and a picture that keeps moving never settles.
        await metal.ensurePipeline(for: viewport.scene.fractal)
        viewport.renderer.draw(in: viewport.view)
        #expect(benchmark.hasStarted)
    }

    /// A frame that failed has no picture to count: its histogram isn't reported. (A failure
    /// simulated by `simulatedFailure` was reported all the same: outside review #7.)
    @Test func aFailedFrameReportsNoHistogram() async throws {
        var scene = SceneModel.reference
        scene.material.mask = MaterialMask(source: .radial)
        // The Material Mask view: no preview there, so a report is never held back as too soon.
        let viewport = await Viewport.compiled(debugView: .mask, scene: scene)
        defer { viewport.close() }
        viewport.renderer.simulatedFailure = { "simulated" }
        viewport.driverReadout.maskIsWanted = true
        await viewport.drawOneFrame()
        #expect(viewport.driverReadout.maskHistogram == nil, "counted from a frame the GPU failed to draw")

        viewport.renderer.simulatedFailure = nil
        _ = try await viewport.drawUntilSettled().get()
        #expect(viewport.driverReadout.maskHistogram != nil)
    }

    /// A picture given up after its retries leaves no image to read: its frames wrote the
    /// image the readers had, so a histogram asked for afterwards (the Color tab opened then)
    /// and the value under the pointer are nothing, not a count of a frame the GPU failed to
    /// draw. (Until 2027-01-01 the failed frame's image stayed the one read.)
    @Test func aPictureGivenUpLeavesNoImageToRead() async throws {
        var scene = SceneModel.reference
        scene.material.mask = MaterialMask(source: .radial)
        // The Material Mask view: no preview there, so every frame writes the one image.
        let viewport = await Viewport.compiled(debugView: .mask, scene: scene)
        defer { viewport.close() }
        viewport.renderer.simulatedFailure = { "simulated" }
        let result = await viewport.drawUntilSettled()
        #expect(throws: ViewportRenderer.ControlFailure.self) { try result.get() }
        viewport.driverReadout.maskIsWanted = true  // no frame is out: counted now, if there is an image
        #expect(viewport.driverReadout.maskHistogram == nil, "counted from a frame the GPU failed to draw")
        #expect(viewport.renderer.maskValue(atImageX: 0.5, y: 0.5) == nil, "read from a frame the GPU failed to draw")

        viewport.renderer.simulatedFailure = nil
        viewport.scene.fractal.scale = 2.1
        _ = try await viewport.drawUntilSettled().get()
        #expect(viewport.driverReadout.maskHistogram != nil)
        #expect(viewport.renderer.maskValue(atImageX: 0.5, y: 0.5) != nil)
    }

    /// A failed frame's image and gradient never become the ones the histogram is counted
    /// from: after a finished picture, a change whose frames all fail leaves the readers the
    /// finished picture's image with its own gradient (the preview's frames write another
    /// image), or none once a failed frame has written that one too. (Until 2027-01-01 it
    /// was the failed frame's image, counted with the new gradient.)
    @Test func aFailedFramesImageIsNotTheOneCounted() async throws {
        let viewport = await Viewport.compiled(debugView: .shaded, sampleTarget: 2, scene: .reference)
        defer { viewport.close() }
        _ = try await viewport.drawUntilSettled().get()
        viewport.driverReadout.isWanted = true
        let finished = try #require(viewport.driverReadout.histogram)

        // Another mapping of the same picture: counted with it, the histogram is another one.
        var squeezed = viewport.scene.material
        squeezed.gradientRepeat = 3
        squeezed.gradientOffset = 0.37
        viewport.scene.material = squeezed
        viewport.renderer.simulatedFailure = { "simulated" }
        let result = await viewport.drawUntilSettled()
        #expect(throws: ViewportRenderer.ControlFailure.self) { try result.get() }
        viewport.driverReadout.isWanted = false
        viewport.driverReadout.isWanted = true
        let counted = viewport.driverReadout.histogram
        #expect(counted == nil || counted == finished, "counted from a frame the GPU failed to draw")

        // The test's own check: a frame that is drawn with the new gradient does count differently.
        viewport.renderer.simulatedFailure = nil
        viewport.scene.camera.yaw += 0.001  // another picture, so it is tried again
        _ = try await viewport.drawUntilSettled().get()
        viewport.driverReadout.isWanted = false
        viewport.driverReadout.isWanted = true
        let drawn = try #require(viewport.driverReadout.histogram)
        #expect(drawn != finished)
    }

    /// The Motion view shows movement while the camera moves and goes back to gray when it stops.
    @Test func theMotionViewIsGrayOnceTheCameraStops() async throws {
        let viewport = await Viewport.compiled(debugView: .motion)
        defer { viewport.close() }
        /// Pixels with a color: motion is red and green, so gray means no motion.
        func coloured(_ image: PixelImage) -> Int {
            stride(from: 0, to: image.bytes.count, by: 4).count {
                let b = Int(image.bytes[$0]), g = Int(image.bytes[$0 + 1]), r = Int(image.bytes[$0 + 2])
                return max(r, g, b) - min(r, g, b) > 2
            }
        }
        _ = try await viewport.drawUntilSettled().get()
        #expect(try await coloured(viewport.picture()) == 0)

        viewport.scene.camera.yaw += 3
        await viewport.drawOneFrame()
        #expect(try await coloured(viewport.picture()) > 100, "the frame that moved shows it")

        _ = try await viewport.drawUntilSettled().get()
        #expect(try await coloured(viewport.picture()) == 0)
    }
}
