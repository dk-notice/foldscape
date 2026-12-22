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
        var scene = SceneModel()

        init(debugView: DebugView, sampleTarget: Int = 1) {
            let metal = ReferenceImageTests.renderer
            let frame = NSRect(x: -2000, y: -2000, width: 64, height: 48)
            view = MTKView(frame: NSRect(origin: .zero, size: frame.size), device: metal.device)
            view.isPaused = true
            view.enableSetNeedsDisplay = true  // no display-link frames between the test's own
            view.autoResizeDrawable = false
            view.drawableSize = frame.size
            window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = view
            renderer = ViewportRenderer(
                view: view, renderer: metal, progress: RenderProgress(),
                sceneSnapshot: { [unowned self] in scene }, debugViewSnapshot: { debugView },
                sampleTargetSnapshot: { sampleTarget }, denoiseSnapshot: { false }, hdrSnapshot: { false },
                finalRenderRunningSnapshot: { false })
        }

        func close() {
            view.isPaused = true
            window.close()
        }

        /// Waits for `samples` samples while drawing like the display link does: on every tick,
        /// unless the viewport has paused itself.
        func drawUntilSettled(_ samples: Int? = nil) async -> Result<ViewportRenderer.SampleWaitResult, ViewportRenderer.ControlFailure> {
            var result: Result<ViewportRenderer.SampleWaitResult, ViewportRenderer.ControlFailure>?
            let wait = Task { result = await renderer.waitForSamples(samples, timeout: .seconds(30)) }
            await Task.yield()
            while result == nil {
                if !view.isPaused { renderer.draw(in: view) }
                try? await Task.sleep(for: .milliseconds(5))
            }
            await wait.value
            return result!
        }

        /// Draws one frame and waits until the GPU is done with it. Paused around it: awake, the
        /// view may draw frames of its own.
        func drawOneFrame() async {
            view.isPaused = true
            await withCheckedContinuation { continuation in
                renderer.onFrameCompleted = { [unowned self] in
                    renderer.onFrameCompleted = nil
                    view.isPaused = true
                    continuation.resume()
                }
                renderer.draw(in: view)
            }
        }

        func picture() async throws -> PixelImage {
            let url = FileManager.default.temporaryDirectory.appending(path: "viewport-\(UUID().uuidString).png")
            defer { try? FileManager.default.removeItem(at: url) }
            _ = try await renderer.captureViewport(to: url)
            return try #require(PixelImage(contentsOf: url))
        }
    }

    /// A failed frame isn't counted: the picture starts again from sample 0 and ends up exactly as
    /// if nothing had gone wrong.
    @Test func aFailedFrameStartsThePictureAgain() async throws {
        let clean = Viewport(debugView: .shaded, sampleTarget: 4), faulty = Viewport(debugView: .shaded, sampleTarget: 4)
        defer { clean.close(); faulty.close() }
        _ = try await clean.drawUntilSettled().get()

        // The third frame to complete fails: whichever sample that is, it had been counted.
        var completed = 0
        faulty.renderer.simulatedFailure = {
            completed += 1
            return completed == 3 ? "simulated" : nil
        }
        let result = try await faulty.drawUntilSettled().get()
        #expect(result.samples == 4 && completed > 3)
        #expect(try await faulty.picture().bytes == clean.picture().bytes)
    }

    @Test func aFailedFrameIsNotReportedAsDrawn() async {
        let viewport = Viewport(debugView: .normals)
        defer { viewport.close() }
        viewport.renderer.simulatedFailure = { "simulated" }
        await viewport.drawOneFrame()
        let url = FileManager.default.temporaryDirectory.appending(path: "failed-\(UUID().uuidString).png")
        await #expect(throws: ViewportRenderer.ControlFailure.self) { try await viewport.renderer.captureViewport(to: url) }
    }

    /// A picture that fails every time is given up after a few tries, and whoever waits for it is
    /// told so; changing the scene tries again.
    @Test func aPictureThatAlwaysFailsIsGivenUp() async throws {
        let viewport = Viewport(debugView: .normals)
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

    /// The Motion view shows movement while the camera moves and goes back to gray when it stops.
    @Test func theMotionViewIsGrayOnceTheCameraStops() async throws {
        let viewport = Viewport(debugView: .motion)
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
