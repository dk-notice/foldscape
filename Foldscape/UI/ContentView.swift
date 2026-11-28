import SwiftUI

/// Everything inside the main window: the viewport with the camera readout and the
/// debug view's key over it.
struct ContentView: View {
    let state: AppState

    var body: some View {
        MetalViewport(state: state)
            .overlay(alignment: .topLeading) { CameraReadout(camera: state.scene.camera, iterations: state.scene.fractal.iterations) }
            .overlay(alignment: .bottomLeading) { DebugViewKey(view: state.debugView) }
            .frame(minWidth: 400, minHeight: 300)
    }
}
