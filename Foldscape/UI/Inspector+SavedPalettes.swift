import AppKit
import SwiftUI

/// What the Palette Library's My Palettes does (step 70d): applying a saved palette, and the
/// questions asked before one is saved, renamed, replaced or moved to the Trash. Where they are
/// kept: `PaletteLibrary`.
extension Inspector {
    /// Writes a saved palette as one undo step: its colours, stops, curve and glow, or with
    /// Colors Only on its colours alone.
    func applySavedPalette(_ palette: SavedPalette) {
        let coloursOnly = state.workspace.appliesColoursOnly
        state.change(\.material, actionName: "\(palette.name) Gradient") {
            $0.applySavedPalette(palette, coloursOnly: coloursOnly)
        }
    }

    /// Asks for a name and saves the gradient in use; a name already taken asks before replacing.
    func saveCurrentPalette() {
        let material = state.scene.material
        let alert = NSAlert()
        alert.messageText = "Save Palette"
        alert.informativeText = "Saves the gradient’s colors, stops, curve and glow. The palette appears under My Palettes in every scene."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.stringValue = "My Palette"
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        guard ControlAlert.run(alert) == .alertFirstButtonReturn else { return }
        do {
            try state.palettes.save(material, named: field.stringValue)
        } catch PaletteLibrary.LibraryError.alreadyExists(let existingName) {
            guard confirmsReplacing(existingName) else { return }
            savePalette(material, named: existingName, replace: true)
        } catch {
            FileMenu.showError("Couldn't save the palette.", error)
        }
    }

    func renameSavedPalette(_ currentName: String) {
        let alert = NSAlert()
        alert.messageText = "Rename Palette"
        alert.informativeText = "Enter a new name for “\(currentName)”."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.stringValue = currentName
        alert.accessoryView = field
        alert.addButton(withTitle: "Rename")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        guard ControlAlert.run(alert) == .alertFirstButtonReturn else { return }
        do {
            try state.palettes.rename(currentName, to: field.stringValue)
        } catch {
            FileMenu.showError("Couldn't rename the palette.", error)
        }
    }

    /// Overwrites a saved palette with the gradient in use, after asking: a file has no Undo.
    func replaceSavedPalette(_ name: String) {
        guard confirmsReplacing(name) else { return }
        savePalette(state.scene.material, named: name, replace: true)
    }

    func deleteSavedPalette(_ name: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Move “\(name)” to the Trash?"
        alert.informativeText = "You can put the palette back from the Trash in Finder. Scenes that use its colors keep them."
        alert.addButton(withTitle: "Move to Trash")
        alert.addButton(withTitle: "Cancel")
        alert.buttons[0].hasDestructiveAction = true
        guard ControlAlert.run(alert) == .alertFirstButtonReturn else { return }
        do {
            try state.palettes.delete(name)
        } catch {
            FileMenu.showError("Couldn't delete the palette.", error)
        }
    }

    /// Opens the Palettes folder in Finder, making it first: a palette file copied in there
    /// appears under My Palettes when Foldscape comes to the front again.
    func showPalettesFolder() {
        let folder = state.palettes.library.folder
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            FileMenu.showError("Couldn't create the palettes folder.", error)
            return
        }
        NSWorkspace.shared.open(folder)
    }

    private func confirmsReplacing(_ name: String) -> Bool {
        let confirm = NSAlert()
        confirm.alertStyle = .warning
        confirm.messageText = "Replace “\(name)”?"
        confirm.informativeText = "The saved palette “\(name)” is overwritten with the current gradient. This can’t be undone."
        confirm.addButton(withTitle: "Cancel")
        confirm.addButton(withTitle: "Replace")
        confirm.buttons[1].hasDestructiveAction = true
        return ControlAlert.run(confirm) == .alertSecondButtonReturn
    }

    private func savePalette(_ material: Material, named name: String, replace: Bool) {
        do {
            try state.palettes.save(material, named: name, replace: replace)
        } catch {
            FileMenu.showError("Couldn't save the palette.", error)
        }
    }
}
