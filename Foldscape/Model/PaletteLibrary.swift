import Foundation

/// Where the user's saved palettes are kept (step 70d): one small file each in
/// `~/Library/Application Support/Foldscape/Palettes/`, named after the palette, beside the
/// Presets folder (`PresetLibrary`, whose file-name rules these follow). A file copied in from
/// someone else is a palette too: `SavedPalette` reads it with `Material`'s decoder and clamps it.
///
/// Tests and `--control` launches pass their own folder, so they never touch the user's palettes.
nonisolated struct PaletteLibrary {
    var folder: URL
    /// Moves a deleted palette file to the Trash; tests pass their own.
    var trashItem: @Sendable (URL) throws -> URL? = PresetLibrary.moveToSystemTrash

    static let standard = PaletteLibrary(
        folder: URL.applicationSupportDirectory.appending(path: "Foldscape/Palettes", directoryHint: .isDirectory))

    static let fileSuffix = ".json"

    enum LibraryError: LocalizedError, Equatable {
        case notFound(String)
        case emptyName
        case alreadyExists(String)

        var errorDescription: String? {
            switch self {
            case .notFound(let name): "Palette “\(name)” could not be found."
            case .emptyName: "Enter a name for the palette."
            case .alreadyExists(let name): "A palette named “\(name)” already exists."
            }
        }
    }

    /// Every readable palette in the folder, sorted by name. A file that isn't a palette (damaged,
    /// half-written, something else's JSON) is skipped.
    func palettes() -> [SavedPalette] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var palettes: [SavedPalette] = []
        for url in files where url.lastPathComponent.hasSuffix(Self.fileSuffix) {
            let name = String(url.lastPathComponent.dropLast(Self.fileSuffix.count))
            // A file named just ".json" would be a palette with no name to show, rename or delete by.
            guard !name.isEmpty else { continue }
            // An ordinary file only, and its size asked first: a link or a pipe would say little
            // about what reading it brings, and a huge file is never read into memory.
            guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  values.isRegularFile == true,
                  let size = values.fileSize, size <= SavedPalette.largestFile,
                  let data = try? Data(contentsOf: url),
                  let palette = try? SavedPalette(name: name, fileData: data) else { continue }
            palettes.append(palette)
        }
        palettes.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return palettes
    }

    /// Saves `material`'s gradient as a palette called `name` and returns the name it got (made
    /// safe as a file name). Refuses to overwrite one of the same name, whatever its capitals,
    /// unless `replace` is true.
    @discardableResult
    func save(_ material: Material, named name: String, replace: Bool = false) throws -> String {
        let fm = FileManager.default
        guard let safeName = PresetLibrary.cleanedFileName(for: name) else { throw LibraryError.emptyName }
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let targetFile = safeName + Self.fileSuffix
        let url = folder.appending(component: targetFile)
        let existingMatch = PresetLibrary.existingCaseInsensitiveMatch(for: targetFile, in: folder)
        if let existingMatch, !replace {
            // Named as it was saved, so the question asked next shows the palette's own name.
            throw LibraryError.alreadyExists(String(existingMatch.dropLast(Self.fileSuffix.count)))
        }
        try SavedPalette(name: safeName, from: material).fileData().write(to: url, options: .atomic)
        // On a case-sensitive volume, replacing "Reef" with "reef" would otherwise leave both.
        if let existingMatch, existingMatch != targetFile {
            let oldURL = folder.appending(component: existingMatch)
            if !PresetLibrary.isSameFile(oldURL, url) {
                try? fm.removeItem(at: oldURL)
            }
        }
        return safeName
    }

    /// Overwrites an existing palette with `material`'s gradient, in its own file: the name is
    /// used as it is, so one named in Finder ("Misc.") is the file replaced, not a cleaned twin.
    func replace(_ name: String, with material: Material) throws {
        let url = try existingURL(named: name)
        try SavedPalette(name: name, from: material).fileData().write(to: url, options: .atomic)
    }

    /// Renames a saved palette's file, refusing a blank name or another palette's name. Returns
    /// the cleaned name.
    @discardableResult
    func rename(_ currentName: String, to proposedName: String) throws -> String {
        let fm = FileManager.default
        let oldURL = try existingURL(named: currentName)
        guard let newName = PresetLibrary.cleanedFileName(for: proposedName) else {
            throw LibraryError.emptyName
        }
        if currentName == newName { return newName }
        let newFile = newName + Self.fileSuffix
        let newURL = folder.appending(component: newFile)
        // Another file of that name, capitals aside, is a collision unless it is this very file
        // (a change of capitals only, on a volume that ignores them).
        if let match = PresetLibrary.existingCaseInsensitiveMatch(for: newFile, in: folder),
           !PresetLibrary.isSameFile(oldURL, folder.appending(component: match)) {
            throw LibraryError.alreadyExists(newName)
        }
        try fm.moveItem(at: oldURL, to: newURL)
        return newName
    }

    /// Moves a saved palette's file to the Trash, where Finder can put it back.
    @discardableResult
    func delete(_ name: String) throws -> URL? {
        try trashItem(existingURL(named: name))
    }

    /// An existing palette's own file. The name is used as it is, never cleaned again, and
    /// nothing outside the folder is ever named.
    private func existingURL(named name: String) throws -> URL {
        guard !name.isEmpty, !name.contains("/") else { throw LibraryError.notFound(name) }
        let url = folder.appending(component: name + Self.fileSuffix)
        guard url.deletingLastPathComponent().standardizedFileURL.path == folder.standardizedFileURL.path,
              FileManager.default.fileExists(atPath: url.path) else {
            throw LibraryError.notFound(name)
        }
        return url
    }
}
