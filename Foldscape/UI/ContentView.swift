import SwiftUI

/// Everything inside the main window. For now that is only the viewport.
struct ContentView: View {
    var body: some View {
        MetalViewport()
            .frame(minWidth: 400, minHeight: 300)
    }
}
