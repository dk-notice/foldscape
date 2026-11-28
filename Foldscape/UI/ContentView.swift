import SwiftUI

/// Everything inside the main window: the viewport with the camera readout over it.
struct ContentView: View {
    let state: AppState

    var body: some View {
        MetalViewport(state: state)
            .overlay(alignment: .topLeading) { CameraReadout(camera: state.camera) }
            .frame(minWidth: 400, minHeight: 300)
    }
}
