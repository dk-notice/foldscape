import Observation

/// The live model the UI edits. SwiftUI views redraw when it changes, and the viewport
/// hands the renderer a copy each frame.
@Observable
final class AppState {
    var scene = SceneModel()
    /// Which picture the viewport shows. A viewing choice, not part of the scene: it won't
    /// be saved with a scene or undone.
    var debugView = DebugView.shaded

    func resetCamera() { scene.camera = OrbitCamera() }
}
