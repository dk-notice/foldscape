import MetalKit
import SwiftUI

/// Puts an `MTKView` (AppKit's view that Metal draws into) inside SwiftUI.
/// This is the only UI file that talks to the renderer.
struct MetalViewport: NSViewRepresentable {
    /// SwiftUI keeps the coordinator alive as long as the view exists. It holds the
    /// renderer because MTKView only keeps a weak reference to its delegate.
    final class Coordinator {
        var renderer: Renderer?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView()
        context.coordinator.renderer = Renderer(view: view)
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {}
}
