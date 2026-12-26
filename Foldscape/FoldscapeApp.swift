import SwiftUI

/// The app's entry point: one window showing the viewport, and the menu bar. Each menu is a file
/// of its own in `UI/` (`FileMenu`, `PresetsMenu`, `StudioMenu`, `MixerMenu`, `TimelineMenu`,
/// `ViewMenu`); quitting, files from Finder and the control channel are `AppDelegate`'s.
@main
struct FoldscapeApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    // A single window, so one state is enough. Files are opened into it (File menu, Finder).
    @State private var state = AppState.forLaunch()
    /// Set once the window has appeared; closing it quits, so it never goes back.
    @State private var windowIsOpen = false

    var body: some Scene {
        WindowGroup("Foldscape") {
            ContentView(state: state)
                // Every `@AppStorage` in the window (the inspector's open sections) is kept in
                // the launch's own preferences: without this a `--control` run wrote the user's.
                .defaultAppStorage(state.userDefaults)
                .onAppear {
                    appDelegate.state = state
                    windowIsOpen = true
                }
        }
        .defaultSize(width: 1440, height: 930)
        // Files opened from Finder go to `AppDelegate.application(_:open:)`. While the window is
        // open SwiftUI must leave them alone: it would make a new window (and renderer) for each.
        // (A `Window` scene instead closes and reopens its window, and closing quits.) But an app
        // launched by opening a file gets its first window only from a scene that takes the file.
        .handlesExternalEvents(matching: windowIsOpen ? [] : ["*"])
        .commands {
            // Open/Save (and no New Window: every window would share the one scene above).
            FileMenu(state: state)
            CommandGroup(after: .undoRedo) {
                let showsHistory = state.workspace.showsUndoHistory
                Button(showsHistory ? "Hide Undo History" : "Show Undo History") {
                    state.workspace.showsUndoHistory.toggle()
                }
                .keyboardShortcut("z", modifiers: [.command, .option])
            }
            PresetsMenu(state: state)
            StudioMenu(state: state)
            MixerMenu(state: state)
            TimelineMenu(state: state)
            ViewMenu(state: state)
            CommandGroup(replacing: .help) {
                Button("Shortcuts & Gestures") { state.workspace.showsShortcuts.toggle() }
                    .keyboardShortcut("/")
            }
        }
    }
}
