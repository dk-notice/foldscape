import SwiftUI

/// Where the process starts: the app, or the bare host the tests run inside.
@main
enum Launch {
    /// True in the process `scripts/test.sh` hosts the tests in (Xcode sets the variable).
    static let hostsTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    static func main() {
        if hostsTests {
            TestHost.main()
        } else {
            FoldscapeApp.main()
        }
    }
}

/// What the tests run inside instead of the app: no window, no viewport, no Studio Browser and
/// no `AppState`, so a test run never reads the user's preferences, presets or palettes and
/// nothing renders beside the tests. Each test builds what it needs (`AppState.forTests`). Until
/// 2027-01-01 the tests ran inside the whole app, which drew its window and 20 preset thumbnails
/// during every run.
struct TestHost: App {
    init() {
        // The app's window used to start this by making the first renderer.
        Renderer.warmListedKernels()
    }

    var body: some Scene {
        // A scene that opens nothing until asked: `App` needs one.
        Settings { EmptyView() }
    }
}

/// The app: one window showing the viewport, and the menu bar. Each menu is a file
/// of its own in `UI/` (`FileMenu`, `PresetsMenu`, `StudioMenu`, `MixerMenu`, `TimelineMenu`,
/// `ViewMenu`); quitting, files from Finder and the control channel are `AppDelegate`'s.
struct FoldscapeApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    // A single window, so one state is enough. Files are opened into it (File menu, Finder).
    @State private var state = AppState.forLaunch()
    /// Set once the window has appeared; closing it quits, so it never goes back.
    @State private var windowIsOpen = false

    var body: some Scene {
        WindowGroup("Foldscape") {
            ContentView(state: state)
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
