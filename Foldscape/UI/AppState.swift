import Observation

/// The live model the UI edits. SwiftUI views redraw when it changes, and the viewport
/// hands the renderer a copy each frame. Step 2 replaces the lone camera with the full
/// scene model (and adds undo).
@Observable
final class AppState {
    var camera = OrbitCamera()

    func resetCamera() { camera = OrbitCamera() }
}
