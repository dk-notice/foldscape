import CoreGraphics
import SwiftUI

/// Renders a single `SceneModel` thumbnail asynchronously through `AppState.renderThumbnail`
/// (backed by `ThumbnailRenderer`). Cancels automatically when scrolled off-screen or dismissed,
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
            if let cached = state.cachedThumbnail?(scene, size, samples) {
                image = cached
                return
            }
            // Clear any stale image when an uncached scene enters this slot (e.g. Variations reroll).
            image = nil
            if debounce > .zero {
                try? await Task.sleep(for: debounce)
                guard !Task.isCancelled else { return }
            }
            guard let render = state.renderThumbnail else { return }
            let rendered = await render(scene, size, samples)
            guard !Task.isCancelled, let rendered else { return }
            image = rendered
        }
    }

    private struct TaskKey: Equatable {
        var scene: SceneModel
        var size: SIMD2<Int>
        var samples: Int
        var isReady: Bool
    }
}
