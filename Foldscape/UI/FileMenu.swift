import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// File → Open… (⌘O), Save (⌘S), Save As… (⇧⌘S), with the standard Mac dialogs.
/// Scenes are JSON files (`SceneFile`). Save writes to the file the scene came from, or asks
/// where to save if there isn't one (a new scene, or one from a preset).
struct FileMenu: Commands {
    let state: AppState

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open…") { open() }
                .keyboardShortcut("o")
        }
        // Before, not replacing: the system's save group also holds Close (⌘W).
        CommandGroup(before: .saveItem) {
            Button("Save") { save() }
                .keyboardShortcut("s")
            Button("Save As…") { saveAs() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
        }
    }

    private func open() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let scene = try SceneFile.scene(from: Data(contentsOf: url))
            state.load(scene, from: url, actionName: "Open Scene")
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
            try SceneFile.data(for: state.scene).write(to: url, options: .atomic)
            state.fileURL = url
        } catch {
            Self.showError("Couldn't save “\(url.lastPathComponent)”.", error)
        }
    }

    static func showError(_ message: String, _ error: Error) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}
