import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// File → Open… (⌘O), Save (⌘S), Save As… (⇧⌘S), Render Final Image… (⌘R), with the standard
/// Mac dialogs. Scenes are JSON files (`SceneFile`). Save writes to the file the scene came
/// from, or asks where to save if there isn't one (a new scene, one from a preset or from a
/// picture). Open also takes a Foldscape PNG or HEIC and loads the scene inside it.
struct FileMenu: Commands {
    let state: AppState

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open…") { Self.afterEditing { open() } }
                .keyboardShortcut("o")
        }
        // Before, not replacing: the system's save group also holds Close (⌘W).
        CommandGroup(before: .saveItem) {
            Button("Save") { Self.afterEditing { save() } }
                .keyboardShortcut("s")
            Button("Save As…") { Self.afterEditing { saveAs() } }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            Divider()
            Button("Render Final Image…") { Self.afterEditing { state.showsFinalRenderDialog = true } }
                .keyboardShortcut("r")
                .disabled(state.finalRender != nil)
        }
    }

    private func open() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json, .png, .heic]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            if url.pathExtension.lowercased() == "json" {
                let contents = try SceneFile.contents(from: Data(contentsOf: url))
                state.load(contents.scene, mixer: contents.mixer, from: url, actionName: "Open Scene")
            } else {
                // A picture isn't a scene file: Save must ask where to save, not write JSON over it.
                // It holds only the picture it shows, so like a preset it replaces end A and keeps B.
                state.load(try SceneFile.scene(fromImageAt: url), from: nil, actionName: "Open Scene")
            }
        } catch {
            Self.showError("Couldn't open “\(url.lastPathComponent)”.", error)
        }
    }

    private func save() {
        if let url = state.fileURL { write(to: url) } else { saveAs() }
    }

    private func saveAs() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = state.fileURL?.lastPathComponent ?? "Untitled.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        write(to: url)
    }

    private func write(to url: URL) {
        do {
            try SceneFile.data(for: state.scene, mixer: state.mixer).write(to: url, options: .atomic)
            state.fileURL = url
        } catch {
            Self.showError("Couldn't save “\(url.lastPathComponent)”.", error)
        }
    }

    /// Ends any typing in an inspector box, then runs `action`. A number box sends its value
    /// only when it loses focus, and menu commands don't take focus: without this, ⌘S right
    /// after typing would save the old value, and a load would get the typed value written
    /// onto it afterwards. The box commits during SwiftUI's next update, so `action` waits a
    /// turn of the run loop.
    static func afterEditing(_ action: @escaping @MainActor () -> Void) {
        NSApp.keyWindow?.makeFirstResponder(nil)
        DispatchQueue.main.async { action() }
    }

    static func showError(_ message: String, _ error: Error) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}
