import SwiftUI

/// The app's entry point: one window showing the viewport.
@main
struct FoldscapeApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    // A single window, so one state is enough. Files are opened into it (File menu).
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup("Foldscape") {
            ContentView(state: state)
        }
        .defaultSize(width: 1440, height: 930)
        .commands {
            // Open/Save (and no New Window: every window would share the one scene above).
            FileMenu(state: state)
            PresetsMenu(state: state)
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
                // Read here for the same reason as debugView above.
                let denoise = state.denoise
                Toggle("Denoise", isOn: Binding(get: { denoise }, set: { state.denoise = $0 }))
                    .keyboardShortcut("d", modifiers: .command)
                Divider()
            }
            // View → Show/Hide Inspector (⌃⌘I), the system's standard command for .inspector.
            InspectorCommands()
        }
    }
}

/// macOS apps normally keep running after their last window closes. Foldscape has a single
/// window, so closing it means "I'm done": quit instead of lingering in the Dock.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
