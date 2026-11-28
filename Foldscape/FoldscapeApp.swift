import SwiftUI

/// The app's entry point: one window showing the viewport.
@main
struct FoldscapeApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    // A single window for now, so one state is enough. Multiple windows, each with its
    // own scene, can come with save/load in step 4.
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup("Foldscape") {
            ContentView(state: state)
        }
        .defaultSize(width: 1440, height: 930)
        .commands {
            // No File → New Window: every window would share the one camera above.
            CommandGroup(replacing: .newItem) {}
            // Sits in the View menu. ⌘0 is the usual "back to the default view" shortcut.
            CommandGroup(before: .toolbar) {
                Button("Reset Camera") { state.resetCamera() }
                    .keyboardShortcut("0", modifiers: .command)
                Divider()
                // ⌘1…⌘5, in menu order. Toggles show a checkmark on the current view.
                // Reading debugView here, in the body, makes the menu rebuild when it changes;
                // a read inside the Binding's closure alone isn't tracked.
                let current = state.debugView
                ForEach(Array(DebugView.allCases.enumerated()), id: \.offset) { index, view in
                    Toggle(view.name, isOn: Binding(
                        get: { current == view },
                        set: { if $0 { state.debugView = view } }
                    ))
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
                }
                Divider()
            }
            // Temporary until the step 3 inspector: step through the iterations to watch
            // detail appear. ⌘] / ⌘[ follow the Mac's usual "more / less" pairing.
            CommandMenu("Fractal") {
                Button("More Iterations") { changeIterations(by: 1) }
                    .keyboardShortcut("]", modifiers: .command)
                Button("Fewer Iterations") { changeIterations(by: -1) }
                    .keyboardShortcut("[", modifiers: .command)
            }
        }
    }

    private func changeIterations(by delta: Int) {
        state.scene.fractal.iterations = (state.scene.fractal.iterations + delta).clamped(to: Fractal.iterationRange)
    }
}

/// macOS apps normally keep running after their last window closes. Foldscape has a single
/// window, so closing it means "I'm done": quit instead of lingering in the Dock.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
