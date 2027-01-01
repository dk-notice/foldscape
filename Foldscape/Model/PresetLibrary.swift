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
    /// Result of scanning a preset folder, including how many matching files couldn't be read or
    /// decoded (e.g. a file still being written by Finder).
    struct LoadedPresets: Equatable {
        var presets: [Preset]
        var unreadableCount: Int
    }

    var builtInFolder: URL
    var userFolder: URL
    /// Moves a deleted preset file to Trash; injectable so tests never touch the user's real `~/.Trash`.
    var trashItem: @Sendable (URL) throws -> URL? = PresetLibrary.moveToSystemTrash

    static func moveToSystemTrash(_ url: URL) throws -> URL? {
        var resultingURL: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &resultingURL)
        return resultingURL as URL?
    }

    static let standard = PresetLibrary(
        builtInFolder: Bundle.main.resourceURL!,
        userFolder: URL.applicationSupportDirectory.appending(path: "Foldscape/Presets", directoryHint: .isDirectory))

    /// A preset is about 10 KB, and a scene saved with a long timeline a few megabytes;
    /// anything bigger in the Presets folder isn't one and is not read.
    static let largestFile = 8 * 1024 * 1024

    /// Built-in presets carry this suffix (`Sandstone.preset.json`), which keeps them apart
    /// from any other JSON in the app's resources.
    static let builtInSuffix = ".preset.json"

    /// The six curated museum-specimen presets that share matched centered framing and a dark
    /// studio backdrop for smooth Mixer and Shuffle B crossfades.
    static let museumSpecimenNames: Set<String> = [
        "Fractal Dodecahedron",
        "Gossamer Cage",
        "Shakudo Carapace",
        "Sierpinski Octahedron",
        "Undertow",
        "Verdigris",
    ]

    /// User-preset rename/delete failures surfaced with a plain-language message.
    enum LibraryError: LocalizedError, Equatable {
        case notFound(String)
        case emptyName
        case alreadyExists(String)

        var errorDescription: String? {
            switch self {
            case .notFound(let name):
                "Preset “\(name)” could not be found."
            case .emptyName:
                "Enter a name for the preset."
            case .alreadyExists(let name):
                "A preset named “\(name)” already exists."
            }
        }
    }

    func builtInPresets() -> [Preset] {
        loadPresets(in: builtInFolder, suffix: Self.builtInSuffix).presets
    }

    func userPresets() -> [Preset] {
        loadUserPresets().presets
    }

    func loadUserPresets() -> LoadedPresets {
        loadPresets(in: userFolder, suffix: ".json")
    }

    /// Saves `scene` as a user preset called `name`. Refuses to overwrite an existing preset of
    /// the same name (case-insensitively) unless `replace` is true. Returns the file it wrote.
    @discardableResult
    func saveUserPreset(_ scene: SceneModel, named name: String, replace: Bool = false) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: userFolder, withIntermediateDirectories: true)
        let safeName = Self.fileName(for: name)
        let targetFile = safeName + ".json"
        let url = userFolder.appending(component: targetFile)
        let existingMatch = Self.existingCaseInsensitiveMatch(for: targetFile, in: userFolder)
        if fm.fileExists(atPath: url.path) || existingMatch != nil {
            guard replace else {
                throw LibraryError.alreadyExists(safeName)
            }
        }
        try SceneFile.data(for: scene).write(to: url, options: .atomic)
        // On a case-sensitive volume, replacing "Pin 1" with "pin 1" would otherwise leave both files.
        if let existingMatch, existingMatch != targetFile {
            let oldURL = userFolder.appending(component: existingMatch)
            if !Self.isSameFile(oldURL, url) {
                try? fm.removeItem(at: oldURL)
            }
        }
        return url
    }

    /// The file in `folder` whose name is `targetFile` but for its capitals (`PaletteLibrary`
    /// uses it too).
    static func existingCaseInsensitiveMatch(for targetFile: String, in folder: URL) -> String? {
        let existingFiles = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return existingFiles.first { $0.caseInsensitiveCompare(targetFile) == .orderedSame }
    }

    /// Renames a saved user preset file on disk, refusing blank names or overwriting another
    /// existing preset. Returns the cleaned file name (without `.json`).
    @discardableResult
    func renameUserPreset(named currentName: String, to proposedName: String) throws -> String {
        let fm = FileManager.default
        let oldURL = try existingUserPresetURL(named: currentName)
        guard let newSafe = Self.cleanedFileName(for: proposedName) else {
            throw LibraryError.emptyName
        }
        if currentName == newSafe { return newSafe }
        let newURL = userFolder.appending(component: newSafe + ".json")
        let isCaseOnlyRename = currentName.caseInsensitiveCompare(newSafe) == .orderedSame
        if fm.fileExists(atPath: newURL.path) {
            // On case-insensitive volumes a case-only rename points to the same file; on
            // case-sensitive volumes, a distinct file with that casing is a true collision.
            if !isCaseOnlyRename || !Self.isSameFile(oldURL, newURL) {
                throw LibraryError.alreadyExists(newSafe)
            }
        } else if !isCaseOnlyRename {
            if Self.existingCaseInsensitiveMatch(for: newSafe + ".json", in: userFolder) != nil {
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
        let url = try existingUserPresetURL(named: name)
        return try trashItem(url)
    }

    /// Resolves an existing user preset's exact file without re-sanitizing its stored name, so
    /// Finder-created names (e.g. trailing dots or spaces) target their own file and never a sibling.
    private func existingUserPresetURL(named name: String) throws -> URL {
        guard !name.isEmpty, !name.contains("/") else {
            throw LibraryError.notFound(name)
        }
        let url = userFolder.appending(component: name + ".json")
        guard url.deletingLastPathComponent().standardizedFileURL.path == userFolder.standardizedFileURL.path,
              FileManager.default.fileExists(atPath: url.path) else {
            throw LibraryError.notFound(name)
        }
        return url
    }

    static func isSameFile(_ a: URL, _ b: URL) -> Bool {
        guard let idA = (try? a.resourceValues(forKeys: [.fileResourceIdentifierKey]))?.fileResourceIdentifier as? NSObject,
              let idB = (try? b.resourceValues(forKeys: [.fileResourceIdentifierKey]))?.fileResourceIdentifier as? NSObject
        else { return false }
        return idA.isEqual(idB)
    }

    /// Cleans a user-typed name into a safe file stem, or `nil` if nothing usable remains.
    static func cleanedFileName(for name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        let safe = trimmed.replacing("/", with: "-").replacing(":", with: "-")
        return safe.isEmpty ? nil : safe
    }

    /// A name made safe as a file name: slashes and colons become dashes, and leading dots
    /// go (a name starting with "." would be a hidden file, invisible in Finder).
    static func fileName(for name: String) -> String {
        cleanedFileName(for: name) ?? "Untitled"
    }

    /// The contents of an ordinary file of at most `limit` bytes; nil for anything else. What
    /// kind of thing it is and its size are asked before reading: a pipe or a device would
    /// hold the window until someone wrote to it, and a huge file would be read whole into
    /// memory. The file is opened once and the open file is what is asked and then read, so
    /// nothing can be put in its place in between; opened without waiting, so a pipe with no
    /// writer returns at once. A link is followed, so a preset kept in another folder and
    /// linked here still works.
    private static func dataOfOrdinaryFile(at url: URL, atMost limit: Int) -> Data? {
        let descriptor = open(url.path, O_RDONLY | O_NONBLOCK)
        guard descriptor >= 0 else { return nil }
        let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        var info = stat()
        guard fstat(descriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size <= limit,
              // One byte past the limit, so a file that grew since it was asked is refused too.
              let data = try? file.read(upToCount: limit + 1), data.count <= limit else { return nil }
        return data
    }

    /// Every readable scene file in `folder` ending in `suffix`, sorted by name. A file that
    /// doesn't read (damaged, half-written, from a newer Foldscape, far too big, or not a file
    /// at all) is counted and skipped rather than failing the menu. A file named just the
    /// suffix is passed over: a preset with no name can't be shown, renamed or deleted.
    private func loadPresets(in folder: URL, suffix: String) -> LoadedPresets {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var presets: [Preset] = []
        var unreadableCount = 0
        for url in files where url.lastPathComponent.hasSuffix(suffix) {
            let name = String(url.lastPathComponent.dropLast(suffix.count))
            guard !name.isEmpty else { continue }
            guard let data = Self.dataOfOrdinaryFile(at: url, atMost: Self.largestFile),
                  let scene = try? SceneFile.scene(from: data) else {
                unreadableCount += 1
                continue
            }
            presets.append(Preset(name: name, scene: scene))
        }
        presets.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return LoadedPresets(presets: presets, unreadableCount: unreadableCount)
    }
}
