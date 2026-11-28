import MetalKit
import SwiftUI

/// Puts the Metal view inside SwiftUI. This is the only UI file that talks to the renderer.
struct MetalViewport: NSViewRepresentable {
    let state: AppState

    /// SwiftUI keeps the coordinator alive as long as the view exists. It holds the
    /// viewport renderer because MTKView only keeps a weak reference to its delegate.
    final class Coordinator {
        var viewportRenderer: ViewportRenderer?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> ViewportView {
        let view = ViewportView(state: state)
        // The renderer pulls copies of the camera, fractal and debug view at the start of every
        // frame. All are values, so the copies can't be changed behind its back.
        context.coordinator.viewportRenderer = ViewportRenderer(
            view: view,
            renderer: Renderer(),
            cameraSnapshot: { [state] in state.camera },
            fractalSnapshot: { [state] in state.fractal },
            debugViewSnapshot: { [state] in state.debugView }
        )
        return view
    }

    func updateNSView(_ view: ViewportView, context: Context) {}
}
