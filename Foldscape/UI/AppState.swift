import Observation

/// The live model the UI edits. SwiftUI views redraw when it changes, and the viewport
/// hands the renderer a copy each frame. Step 3 replaces the lone camera with the full
/// scene model (and adds undo).
@Observable
final class AppState {
    var camera = OrbitCamera()
    /// Which picture the viewport shows. A viewing choice, not part of the scene: it won't
    /// be saved with a scene or undone.
    var debugView = DebugView.shaded

    func resetCamera() { camera = OrbitCamera() }
}
