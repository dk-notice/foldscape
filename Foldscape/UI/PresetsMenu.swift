import AppKit
import SwiftUI

/// The Presets menu: the built-in presets, the user's own, Save as Preset… and Show Presets
/// Folder. Choosing one loads it like opening a file (one undo step for the shape). Where
/// presets live: `PresetLibrary`. The lists are reread whenever the app comes to the front
/// (`ContentView`), so presets added or deleted in Finder show up.
struct PresetsMenu: Commands {
    let state: AppState

    var body: some Commands {
        CommandMenu("Presets") {
            let showsBrowser = state.showsStudioBrowser
            Button(showsBrowser ? "Hide Preset & Symmetry Browser" : "Show Preset & Symmetry Browser") {
                state.showsStudioBrowser.toggle()
            }
            .keyboardShortcut("b", modifiers: [.command, .option])
            Divider()
            // Read here, in the body, so the menu rebuilds when the lists change.
            let builtIn = state.builtInPresets, user = state.userPresets
            ForEach(builtIn, id: \.name) { preset in
                Button(preset.name) { FileMenu.afterEditing { choose(preset) } }
            }
            if !user.isEmpty {
                Divider()
                ForEach(user, id: \.name) { preset in
                    Button(preset.name) { FileMenu.afterEditing { choose(preset) } }
                }
            }
            Divider()
            Button("Save as Preset…") {
                FileMenu.afterEditing { Self.saveAsPreset(state: state, scene: state.shownScene.clamped()) }
            }
            Button("Show Presets Folder") { showFolder() }
        }
    }

    private func choose(_ preset: Preset) {
        // No file: a preset isn't the user's to overwrite, so Save asks where to put it.
        state.load(preset.scene, from: nil, actionName: "Choose Preset")
    }

    static func saveAsPreset(state: AppState, scene: SceneModel, suggestedName: String? = nil) {
        let alert = NSAlert()
        alert.messageText = "Save as Preset"
        alert.informativeText = "The preset appears in the Presets menu and Studio Browser."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.stringValue = suggestedName ?? state.fileURL?.deletingPathExtension().lastPathComponent ?? "My Preset"
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try state.presetLibrary.saveUserPreset(scene.clamped(), named: field.stringValue)
            state.reloadPresets()
        } catch {
            FileMenu.showError("Couldn't save the preset.", error)
        }
    }

    private func showFolder() {
        let folder = state.presetLibrary.userFolder
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            FileMenu.showError("Couldn't create the presets folder.", error)
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }
}
