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
        state.onViewportNeedsRedraw = { [weak view] in view?.isPaused = false }
        state.onPivotMoved = { [weak view] in view?.flashPivotReticle() }
        let viewportRenderer = ViewportRenderer(
            view: view,
            renderer: renderer,
            progress: state.viewport.renderProgress,
            sceneSnapshot: { [state] in state.pictureScene },
            debugViewSnapshot: { [state] in state.viewport.debugView },
            sampleTargetSnapshot: { [state] in state.viewport.sampleTarget },
            denoiseSnapshot: { [state] in state.viewport.denoise },
            hdrSnapshot: { [state] in state.viewport.hdr },
            finalRenderRunningSnapshot: { [state] in state.isRendering },
            isPlayingSnapshot: { [state] in state.isPlaying },
            previewResolutionSnapshot: { [state] in state.viewport.previewResolution },
            previewFrameRateFloorSnapshot: { [state] in state.viewport.previewFrameRateFloor },
            benchmark: state.benchmarkRequest.map { request in
                let benchmark = OrbitBenchmark(seconds: request.seconds, label: request.label)
                benchmark.onFinish = { [state] line in state.benchmarkFinished(line) }
                return benchmark
            }
        )
        context.coordinator.viewportRenderer = viewportRenderer
        state.waitForSamples = { [weak viewportRenderer] requested, timeout in
            guard let viewportRenderer else {
                return .failure(ViewportRenderer.ControlFailure("viewport is not ready"))
            }
            return await viewportRenderer.waitForSamples(requested, timeout: timeout)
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
        // Read every observed property that affects the rendered picture so SwiftUI wakes the
        // paused MTKView whenever any of them changes (unobserved drags wake via `onViewportNeedsRedraw`).
        _ = (state.liveScene, state.mixer, state.timeline, state.currentTime, state.playback,
             state.usesCustomCamera, state.customCamera, state.unkeyedPreview,
             state.viewport.debugView, state.viewport.sampleTarget, state.viewport.denoise, state.viewport.hdr,
             state.viewport.previewResolution, state.viewport.previewFrameRateFloor, state.isRendering,
             state.viewport.solosLight, state.viewport.selectedLight)
        view.isPaused = false
    }
}
