import MetalKit
import SwiftUI

/// Puts the Metal view inside SwiftUI. This is the only UI file that talks to the renderer.
struct MetalViewport: NSViewRepresentable {
    let state: AppState

    /// SwiftUI keeps the coordinator alive as long as the view exists. It holds the
    /// renderer because MTKView only keeps a weak reference to its delegate.
    final class Coordinator {
        var renderer: Renderer?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> ViewportView {
        let view = ViewportView(state: state)
        // The renderer pulls a copy of the camera at the start of every frame.
        // OrbitCamera is a struct, so the copy can't be changed behind its back.
        context.coordinator.renderer = Renderer(view: view) { [state] in state.camera }
        return view
    }

    func updateNSView(_ view: ViewportView, context: Context) {}
}
