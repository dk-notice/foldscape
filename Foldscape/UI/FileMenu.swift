import AppKit
import SwiftUI

/// File → New Scene (⌘N), Open… (⌘O), Open Recent, Save (⌘S), Save As… (⇧⌘S), Render Final
/// Image… (⌘R), with the standard Mac dialogs. The work is in `AppState+Files`: scenes are
/// `.foldscape` files (JSON, `SceneFile`); Open also takes older `.json` scenes and Foldscape PNG
/// or HEIC pictures. Save writes to the file the scene came from, or asks where (a new scene, one
/// from a preset or a picture). New Scene and Opening over unsaved changes ask "Save changes?" first.
struct FileMenu: Commands {
    let state: AppState

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Scene") { Self.afterEditing { state.newSceneAfterAsking() } }
                .keyboardShortcut("n")
            Divider()
            Button("Open…") { Self.afterEditing { state.openWithPanel() } }
                .keyboardShortcut("o")
            // Read here, so the menu rebuilds when the list changes.
            let recentFiles = state.recentFiles
            Menu("Open Recent") {
                ForEach(recentFiles, id: \.self) { url in
                    Button(url.lastPathComponent) { Self.afterEditing { state.openAfterAsking(url) } }
                }
                Divider()
                Button("Clear Menu") { state.clearRecentFiles() }
                    .disabled(recentFiles.isEmpty)
            }
        }
        // Before, not replacing: the system's save group also holds Close (⌘W).
        CommandGroup(before: .saveItem) {
            Button("Save") { Self.afterEditing { state.save() } }
                .keyboardShortcut("s")
            Button("Save As…") { Self.afterEditing { state.saveAs() } }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            Divider()
            Button("Render Final Image…") { Self.afterEditing { state.showsFinalRenderDialog = true } }
                .keyboardShortcut("r")
                .disabled(state.isRendering)
            Button("Render Video…") { Self.afterEditing { state.showsVideoRenderDialog = true } }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(state.isRendering || state.timeline.isEmpty)
        }
    }

    /// Ends any typing in an inspector box, then runs `action`. A number box sends its value
    /// only when it loses focus, and menu commands don't take focus: without this, ⌘S right
    /// after typing would save the old value, and a load would get the typed value written
    /// onto it afterwards. The box commits during SwiftUI's next update, so `action` waits a
    /// turn of the run loop: `DispatchQueue.main.async` on purpose, since a `Task` might run
    /// before that update.
    static func afterEditing(_ action: @escaping @MainActor () -> Void) {
        endTyping()
        DispatchQueue.main.async { action() }
    }

    /// Async equivalent of `afterEditing(_:)` for control-channel commands: ends any active text
    /// edit and waits one main-queue turn so SwiftUI commits the typed value before the command
    /// runs. Returns immediately when no text field is focused.
    static func finishEditing() async {
        guard isTyping else { return }
        endTyping()
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    /// True when any window currently has a text field editor focused.
    static var isTyping: Bool {
        NSApp.windows.contains { $0.firstResponder is NSTextView }
    }

    /// Ends typing in a number box, so it sends its value (during SwiftUI's next update) before
    /// whatever comes next: a move on the ruler, playback, a menu command (`afterEditing`).
    /// Looks for the window being typed in (its first responder is the shared field editor)
    /// rather than the key window, which is nil while the app isn't the active one.
    static func endTyping() {
        for window in NSApp.windows where window.firstResponder is NSTextView {
            window.makeFirstResponder(nil)
        }
    }

    /// Ends any typing for Quit, which has to come round again on the next turn when there was some.
    /// False when nothing was being typed, or a box wouldn't let go (asking again wouldn't help).
    static func endsTypingUnderWay() -> Bool {
        guard isTyping else { return false }
        endTyping()
        return !isTyping
    }

    static func showError(_ message: String, _ error: Error) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = error.localizedDescription
        ControlAlert.run(alert)
    }
}
