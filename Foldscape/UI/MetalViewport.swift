import MetalKit
import SwiftUI

/// Puts the Metal view inside SwiftUI. This is the only UI file that talks to the renderer.
struct MetalViewport: NSViewRepresentable {
    let state: AppState

    /// SwiftUI keeps the coordinator alive as long as the view exists. It holds the
    /// viewport renderer because MTKView only keeps a weak reference to its delegate.
    final class Coordinator {
        var viewportRenderer: ViewportRenderer?
        var thumbnailRenderer: ThumbnailRenderer?
        /// Reads everything the viewport renderer pulls from the app each frame, by calling the
        /// very closures it was given (`makeNSView`), so `updateNSView` observes exactly that.
        var readRenderInputs: () -> Void = {}
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> ViewportView {
        let view = ViewportView(state: state)
        // The renderer pulls copies of the scene and viewing choices at the start of every
        // frame. All are values, so the copies can't be changed behind its back.
        let renderer = Renderer()
        renderer.warmPipelinesInBackground(startingWith: PipelineKey(for: state.scene.fractal))
        view.probeSurface = { [renderer] scene, x, y, pixelSize, completion in
            renderer.probeSurface(scene: scene, imageX: x, y: y, pixelSize: pixelSize, completion: completion)
        }
        view.probeZoom = { [renderer] scene, x, y, pixelSize, completion in
            renderer.probeZoom(scene: scene, imageX: x, y: y, pixelSize: pixelSize, completion: completion)
        }
        view.kernelIsReady = { [renderer, state] scene in
            renderer.hasWindowKernels(for: scene.fractal, shaded: state.viewport.options.debugView == .shaded)
        }
        state.onViewportNeedsRedraw = { [weak view] in view?.isPaused = false }
        state.onPivotMoved = { [weak view] in view?.flashPivotReticle() }
        // The four things the viewport renderer pulls. A new one is added here and to
        // `readRenderInputs` below; a new viewing choice is a field of `ViewportOptions` and
        // needs neither.
        let sceneSnapshot = { [state] in state.pictureScene }
        let optionsSnapshot = { [state] in state.viewport.options }
        let finalRenderRunningSnapshot = { [state] in state.isRendering }
        let isPlayingSnapshot = { [state] in state.isPlaying }
        context.coordinator.readRenderInputs = {
            _ = (sceneSnapshot(), optionsSnapshot(), finalRenderRunningSnapshot(), isPlayingSnapshot())
        }
        let viewportRenderer = ViewportRenderer(
            view: view,
            renderer: renderer,
            progress: state.viewport.renderProgress,
            driverReadout: state.viewport.driverReadout,
            sceneSnapshot: sceneSnapshot,
            optionsSnapshot: optionsSnapshot,
            finalRenderRunningSnapshot: finalRenderRunningSnapshot,
            isPlayingSnapshot: isPlayingSnapshot,
            benchmark: state.benchmarkRequest.map { request in
                let benchmark = OrbitBenchmark(seconds: request.seconds, label: request.label)
                benchmark.onFinish = { [state] line in state.benchmarkFinished(line) }
                return benchmark
            }
        )
        // The Light Guide follows the scene each frame is drawn from (step 83), so it moves
        // with an orbit or a light drag, which SwiftUI doesn't watch.
        viewportRenderer.onSceneDrawn = { [weak view, state] scene, lensDistortion in
            guard let view else { return }
            let aspect = view.bounds.height > 0 ? view.bounds.width / view.bounds.height : 0
            view.showLightGuide(state.lightGuide(in: scene, lensDistortion: lensDistortion, aspect: aspect))
        }
        context.coordinator.viewportRenderer = viewportRenderer
        state.waitForSamples = { [weak viewportRenderer] requested, timeout in
            guard let viewportRenderer else {
                return .failure(ViewportRenderer.ControlFailure("viewport is not ready"))
            }
            return await viewportRenderer.waitForSamples(requested, timeout: timeout)
        }
        state.readDriverValue = { [weak viewportRenderer] x, y in
            viewportRenderer?.driverValue(atImageX: x, y: y)
        }
        state.readMaskValue = { [weak viewportRenderer] x, y in
            viewportRenderer?.maskValue(atImageX: x, y: y)
        }
        state.measureLight = { [weak viewportRenderer] in
            guard let viewportRenderer else {
                return .failure(ViewportRenderer.ControlFailure("viewport is not ready"))
            }
            return await viewportRenderer.meteredLight()
        }
        state.captureViewport = { [weak viewportRenderer] url in
            guard let viewportRenderer else {
                throw ViewportRenderer.ControlFailure("viewport is not ready")
            }
            return try await viewportRenderer.captureViewport(to: url)
        }
        // Final renders share the window's renderer, so its compiled pipelines are reused.
        state.makeFinalRender = { [renderer] scene, size, samples, randomOffset, adaptiveSampling in
            FinalRender(renderer: renderer, scene: scene, width: size.x, height: size.y, samples: samples,
                        randomOffset: randomOffset, adaptiveSampling: adaptiveSampling)
        }
        state.measureExportCost = { [renderer] scenes, aspect in
            try? await ExportTrial.secondsPerPixelSample(renderer: renderer, scenes: scenes, aspect: aspect)
        }
        state.measureFraming = { [renderer] scene, aspect in await renderer.frameShape(scene: scene, aspect: aspect) }
        state.measureGetOut = { [renderer] scene in await renderer.getOut(scene: scene) }
        state.measureCenter = { [renderer] scene, detailHeight in
            await renderer.probeCenter(scene: scene, detailHeight: detailHeight)
        }
        state.measureSurfaceSpot = { [renderer, weak view] scene, x, y in
            // At the picture's own size in pixels, so the ray stops where the picture's does.
            guard let view else { return nil }
            let size = SIMD2(Int(view.drawableSize.width), Int(view.drawableSize.height))
            guard size.x > 0, size.y > 0 else { return nil }
            return await renderer.probeSpot(scene: scene, imageX: x, y: y, pixelSize: size)
        }
        state.measureLowestPoint = { [renderer] scene in await renderer.lowestPoint(scene: scene) }
        state.resolveMutation = { [renderer] scope, scene, strength, seed, aspect, shownScene in
            await renderer.safeMutation(scope: scope, of: scene, strength: strength, seed: seed,
                                        aspect: aspect, shownScene: shownScene)
        }
        state.resolveVariations = { [renderer] scope, scene, strength, baseSeed, count, aspect, shownScene in
            await renderer.safeVariations(scope: scope, of: scene, strength: strength, baseSeed: baseSeed,
                                          count: count, aspect: aspect, shownScene: shownScene)
        }
        let thumbnails = ThumbnailRenderer(renderer: renderer) { [state] in
            state.viewport.renderProgress.isFollowingTheMouse || state.isPlaying || state.isRendering
        }
        context.coordinator.thumbnailRenderer = thumbnails
        state.renderThumbnail = { [weak thumbnails] scene, size, samples, priority in
            await thumbnails?.render(scene: scene, size: size, samples: samples, priority: priority)
        }
        state.cachedThumbnail = { [weak thumbnails] scene, size, samples in
            thumbnails?.cached(scene: scene, size: size, samples: samples)
        }
        state.isThumbnailRendererReady = true
        return view
    }

    func updateNSView(_ view: ViewportView, context: Context) {
        // SwiftUI calls this again when anything read here changes. Reading what the renderer
        // itself pulls (the picture's scene, the viewing options, whether a final render or
        // playback is on) makes that exactly the set a paused, converged MTKView must wake for:
        // nothing to list by hand, and nothing to forget (unobserved drags wake it through
        // `onViewportNeedsRedraw`).
        context.coordinator.readRenderInputs()
        // Read here so that a paused view wakes for them too: the next frame hands the view
        // its guide (`onSceneDrawn`).
        _ = (state.showsLightGuide, state.shownLight)
        view.isPaused = false
        view.eyedropperIsOn = state.viewport.eyedropperIsOn || state.viewport.maskEyedropperIsOn
            || state.viewport.lightClickTool != nil
    }
}
