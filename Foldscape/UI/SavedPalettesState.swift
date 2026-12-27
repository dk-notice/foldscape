import Foundation
import Observation

/// The user's saved palettes as the Palette Library shows them (step 70d): the list read from
/// the Palettes folder (`PaletteLibrary`), read again after each save, rename or delete and when
/// the app comes to the front, so a file added in Finder shows up. Not part of a scene: nothing
/// here is saved in a file or undone.
@Observable
final class SavedPalettesState {
    private(set) var palettes: [SavedPalette] = []
    @ObservationIgnored let library: PaletteLibrary

    init(library: PaletteLibrary) {
        self.library = library
        reload()
    }

    func reload() {
        let next = library.palettes()
        if palettes != next { palettes = next }
    }

    /// Saves `material`'s gradient under `name`. Throws `PaletteLibrary.LibraryError.alreadyExists`
    /// for a name already taken, leaving the list as it was.
    func save(_ material: Material, named name: String) throws {
        try library.save(material, named: name)
        reload()
    }

    /// Overwrites the palette called `name` with `material`'s gradient.
    func replace(_ name: String, with material: Material) throws {
        defer { reload() }
        try library.replace(name, with: material)
    }

    /// Renames a palette; the list is read again even on an error, so one deleted in Finder goes.
    func rename(_ currentName: String, to proposedName: String) throws {
        defer { reload() }
        try library.rename(currentName, to: proposedName)
    }

    /// Moves a palette to the Trash. One already gone (deleted in Finder) is no error.
    func delete(_ name: String) throws {
        defer { reload() }
        do {
            try library.delete(name)
        } catch PaletteLibrary.LibraryError.notFound {}
    }
}
