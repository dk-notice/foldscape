import Foundation

/// A named starting scene, from the app (built in) or saved by the user.
nonisolated struct Preset: Codable, Equatable {
    var name: String
    var scene: SceneModel
}

/// Where presets come from and go:
/// - Built-in presets: the scene files in `Foldscape/Presets/` in the repo, copied into the
///   app when it's built (`builtInFolder`, the app's resources). Read-only.
/// - The user's presets: scene files in `~/Library/Application Support/Foldscape/Presets/`
///   (`userFolder`). macOS doesn't guard that folder, so there are no access prompts.
///
/// Every preset is an ordinary scene file (`SceneFile`), named after its file. Tests pass
/// their own folders, so they never touch the user's presets.
nonisolated struct PresetLibrary {
    var builtInFolder: URL
    var userFolder: URL

    static let standard = PresetLibrary(
        builtInFolder: Bundle.main.resourceURL!,
        userFolder: URL.applicationSupportDirectory.appending(path: "Foldscape/Presets"))

    /// Built-in presets carry this suffix (`Sandstone.preset.json`), which keeps them apart
    /// from any other JSON in the app's resources.
    static let builtInSuffix = ".preset.json"

    /// The six curated museum-specimen presets that share matched centered framing and a dark
    /// studio backdrop for smooth Mixer and Shuffle B crossfades.
    static let museumSpecimenNames: Set<String> = [
        "Fractal Dodecahedron",
        "Glazed Celadon",
        "Ivory Radiolarian",
        "Kintsugi Basalt",
        "Obsidian Geode",
        "Sierpinski Octahedron",
    ]

    /// User-preset rename/delete failures surfaced with a plain-language message.
    enum LibraryError: LocalizedError, Equatable {
        case notFound(String)
        case alreadyExists(String)

        var errorDescription: String? {
            switch self {
            case .notFound(let name):
                "Preset “\(name)” could not be found."
            case .alreadyExists(let name):
                "A preset named “\(name)” already exists."
            }
        }
    }

    func builtInPresets() -> [Preset] {
        presets(in: builtInFolder, suffix: Self.builtInSuffix)
    }

    func userPresets() -> [Preset] {
        presets(in: userFolder, suffix: ".json")
    }

    /// Saves `scene` as a user preset called `name`, replacing one of the same name.
    /// Returns the file it wrote.
    @discardableResult
    func saveUserPreset(_ scene: SceneModel, named name: String) throws -> URL {
        try FileManager.default.createDirectory(at: userFolder, withIntermediateDirectories: true)
        let url = userFolder.appending(path: Self.fileName(for: name) + ".json")
        try SceneFile.data(for: scene).write(to: url, options: .atomic)
        return url
    }

    /// Renames a saved user preset file on disk, refusing to overwrite another existing preset.
    /// Returns the cleaned file name (without `.json`).
    @discardableResult
    func renameUserPreset(named currentName: String, to proposedName: String) throws -> String {
        let fm = FileManager.default
        let oldSafe = Self.fileName(for: currentName)
        let newSafe = Self.fileName(for: proposedName)
        let oldURL = userFolder.appending(path: oldSafe + ".json")
        guard fm.fileExists(atPath: oldURL.path) else {
            throw LibraryError.notFound(currentName)
        }
        if oldSafe == newSafe { return newSafe }
        let newURL = userFolder.appending(path: newSafe + ".json")
        let isCaseOnlyRename = oldSafe.caseInsensitiveCompare(newSafe) == .orderedSame
        if !isCaseOnlyRename {
            let existingFiles = (try? fm.contentsOfDirectory(atPath: userFolder.path)) ?? []
            let targetFile = newSafe + ".json"
            if fm.fileExists(atPath: newURL.path)
                || existingFiles.contains(where: { $0.caseInsensitiveCompare(targetFile) == .orderedSame }) {
                throw LibraryError.alreadyExists(newSafe)
            }
        }
        try fm.moveItem(at: oldURL, to: newURL)
        return newSafe
    }

    /// Moves a saved user preset file to the macOS Trash so it remains recoverable from Finder.
    /// Returns the trashed URL when macOS reports one.
    @discardableResult
    func deleteUserPreset(named name: String) throws -> URL? {
        let fm = FileManager.default
        let url = userFolder.appending(path: Self.fileName(for: name) + ".json")
        guard fm.fileExists(atPath: url.path) else {
            throw LibraryError.notFound(name)
        }
        var resultingURL: NSURL?
        try fm.trashItem(at: url, resultingItemURL: &resultingURL)
        return resultingURL as URL?
    }

    /// A name made safe as a file name: slashes and colons become dashes, and leading dots
    /// go (a name starting with "." would be a hidden file, invisible in Finder).
    static func fileName(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        let safe = trimmed.replacing("/", with: "-").replacing(":", with: "-")
        return safe.isEmpty ? "Untitled" : safe
    }

    /// Every readable scene file in `folder` ending in `suffix`, sorted by name. A file that
    /// doesn't read (damaged, or from a newer Foldscape) is skipped rather than failing the menu.
    private func presets(in folder: URL, suffix: String) -> [Preset] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { $0.lastPathComponent.hasSuffix(suffix) }
            .compactMap { url in
                guard let data = try? Data(contentsOf: url),
                      let scene = try? SceneFile.scene(from: data) else { return nil }
                return Preset(name: String(url.lastPathComponent.dropLast(suffix.count)), scene: scene)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
