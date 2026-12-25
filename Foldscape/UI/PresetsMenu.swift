import AppKit
import SwiftUI

/// The Presets menu: the built-in presets, the user's own, Save as Preset… and Show Presets
/// Folder. Choosing one loads it like opening a file (one undo step for the shape). Where
/// presets live: `PresetLibrary`. `PresetFolderWatcher` watches the user presets folder live
/// (and `ContentView` also reloads on activation), so presets added, renamed, or deleted in
/// Finder update immediately.
struct PresetsMenu: Commands {
    let state: AppState

    var body: some Commands {
        CommandMenu("Presets") {
            // Read here, in the body, so the menu rebuilds when the lists change.
            let builtIn = state.studio.builtInPresets, user = state.studio.userPresets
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
        alert.informativeText = "The preset appears in the Presets menu and Studio Drawer."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.stringValue = suggestedName ?? state.fileURL?.deletingPathExtension().lastPathComponent ?? "My Preset"
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        guard ControlAlert.run(alert) == .alertFirstButtonReturn else { return }
        let clamped = scene.clamped()
        do {
            try state.studio.presetLibrary.saveUserPreset(clamped, named: field.stringValue)
            state.studio.reloadUserPresets()
        } catch PresetLibrary.LibraryError.alreadyExists(let existingName) {
            let confirm = NSAlert()
            confirm.alertStyle = .warning
            confirm.messageText = "Replace “\(existingName)”?"
            confirm.informativeText = "A preset named “\(existingName)” already exists. Replacing it overwrites the saved preset."
            confirm.addButton(withTitle: "Cancel")
            confirm.addButton(withTitle: "Replace")
            confirm.buttons[1].hasDestructiveAction = true
            guard ControlAlert.run(confirm) == .alertSecondButtonReturn else { return }
            do {
                try state.studio.presetLibrary.saveUserPreset(clamped, named: field.stringValue, replace: true)
                state.studio.reloadUserPresets()
            } catch {
                FileMenu.showError("Couldn't save the preset.", error)
            }
        } catch {
            FileMenu.showError("Couldn't save the preset.", error)
        }
    }

    /// Prompts for a new name for a saved user preset and reloads presets (including on failure,
    /// so externally deleted presets disappear). Refuses collisions cleanly with an alert, leaving
    /// both presets untouched.
    static func renameUserPreset(state: AppState, named currentName: String) {
        let alert = NSAlert()
        alert.messageText = "Rename Preset"
        alert.informativeText = "Enter a new name for “\(currentName)”."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.stringValue = currentName
        alert.accessoryView = field
        alert.addButton(withTitle: "Rename")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        guard ControlAlert.run(alert) == .alertFirstButtonReturn else { return }
        do {
            try state.studio.renameUserPreset(named: currentName, to: field.stringValue)
        } catch {
            FileMenu.showError("Couldn't rename the preset.", error)
        }
    }

    /// Asks to confirm before moving a saved user preset to the macOS Trash.
    static func deleteUserPreset(state: AppState, named name: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Move “\(name)” to the Trash?"
        alert.informativeText = "You can put the preset back from the Trash in Finder."
        alert.addButton(withTitle: "Move to Trash")
        alert.addButton(withTitle: "Cancel")
        alert.buttons[0].hasDestructiveAction = true
        guard ControlAlert.run(alert) == .alertFirstButtonReturn else { return }
        do {
            try state.studio.deleteUserPreset(named: name)
        } catch {
            FileMenu.showError("Couldn't delete the preset.", error)
        }
    }

    private func showFolder() {
        let folder = state.studio.presetLibrary.userFolder
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            state.studio.reloadUserPresets()
        } catch {
            FileMenu.showError("Couldn't create the presets folder.", error)
            return
        }
        NSWorkspace.shared.open(folder)
    }
}
