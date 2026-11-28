import SwiftUI

/// The app's entry point: one window showing the viewport.
@main
struct FoldscapeApp: App {
    var body: some Scene {
        WindowGroup("Foldscape") {
            ContentView()
        }
        .defaultSize(width: 1000, height: 700)
    }
}
