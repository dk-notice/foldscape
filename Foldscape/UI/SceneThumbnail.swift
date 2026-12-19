import CoreGraphics
import SwiftUI

/// Renders a single `SceneModel` thumbnail asynchronously through `AppState.renderThumbnail`
/// (backed by `ThumbnailRenderer`): paints a fast 4-sample draft first so every visible tile
/// appears immediately, then quietly refines to `samples` (16 by default) once all drafts are
/// painted and the viewport is idle. Cancels automatically when scrolled off-screen or dismissed,
/// and optionally debounces live-scene previews so slider drags never trigger redundant work.
struct SceneThumbnail: View {
    let state: AppState
    let scene: SceneModel
    var size: SIMD2<Int> = ThumbnailRenderer.defaultSize
    var samples: Int = ThumbnailRenderer.defaultSamples
    var debounce: Duration = .zero

    @State private var image: CGImage?

    var body: some View {
        ZStack {
            Rectangle().fill(.black.opacity(0.28))
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
            } else {
                ProgressView()
                    .controlSize(.mini)
                    .opacity(0.5)
            }
        }
        .aspectRatio(CGFloat(size.x) / CGFloat(max(size.y, 1)), contentMode: .fit)
        .clipped()
        .task(id: TaskKey(scene: scene, size: size, samples: samples, isReady: state.isThumbnailRendererReady)) {
            await Self.loadImage(
                scene: scene,
                size: size,
                samples: samples,
                debounce: debounce,
                cachedThumbnail: state.cachedThumbnail,
                renderThumbnail: state.renderThumbnail
            ) { image = $0 }
        }
    }

    static func loadImage(
        scene: SceneModel,
        size: SIMD2<Int>,
        samples: Int,
        debounce: Duration,
        cachedThumbnail: ((SceneModel, SIMD2<Int>, Int) -> CGImage?)?,
        renderThumbnail: ((SceneModel, SIMD2<Int>, Int, ThumbnailRenderer.Priority) async -> CGImage?)?,
        setImage: (CGImage?) -> Void
    ) async {
        // Fast path: refined thumbnail is already cached.
        if let cached = cachedThumbnail?(scene, size, samples) {
            setImage(cached)
            return
        }

        let draftSamples = ThumbnailRenderer.draftSamples
        let needsTwoPasses = samples > draftSamples

        // If a 4-sample draft is already cached, show it immediately without flashing a spinner
        // and jump straight to background refinement.
        var hasDraft = false
        if needsTwoPasses, let cachedDraft = cachedThumbnail?(scene, size, draftSamples) {
            setImage(cachedDraft)
            hasDraft = true
        } else if debounce == .zero {
            // Clear any stale image when an uncached scene enters this slot immediately (e.g. Variations reroll).
            // Debounced live-scene slots keep showing their previous image until the replacement arrives.
            setImage(nil)
        }

        if !hasDraft, debounce > .zero {
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled else { return }
            if let cached = cachedThumbnail?(scene, size, samples) {
                setImage(cached)
                return
            }
        }
        guard let render = renderThumbnail else { return }

        if needsTwoPasses {
            if !hasDraft {
                guard let draft = await render(scene, size, draftSamples, .draft), !Task.isCancelled else {
                    return
                }
                setImage(draft)
            }
            guard let refined = await render(scene, size, samples, .refined), !Task.isCancelled else {
                return
            }
            setImage(refined)
        } else {
            guard let rendered = await render(scene, size, samples, .draft), !Task.isCancelled else {
                return
            }
            setImage(rendered)
        }
    }

    private struct TaskKey: Equatable {
        var scene: SceneModel
        var size: SIMD2<Int>
        var samples: Int
        var isReady: Bool
    }
}
