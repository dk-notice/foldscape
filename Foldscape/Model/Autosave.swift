import Foundation

/// The crash backup (step 27b): while there are unsaved changes, the app writes them here every
/// so often (`AppState+Autosave`), and a clean quit deletes them. So a backup found at launch means
/// the app didn't quit cleanly (a crash, Force Quit, power cut), and its changes are offered back.
///
/// Two files in one folder:
/// - `Scene.foldscape`: scene, mixer and timeline, an ordinary scene file (`SceneFile`);
/// - `Source.json`: the file those changes belong to, so Save after restoring writes there.
///   Written second, so a backup whose scene is newer than its note can only name an older file
///   when both were changed at once, and then only until the next write.
///
/// Not a document app's autosave: Save, Open and the scene file are untouched (`AppState+Files`).
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Autosave {
    let folder: URL

    /// `~/Library/Application Support/Foldscape/Autosave`.
    static let standard = Autosave(folder: URL.applicationSupportDirectory
        .appending(path: "Foldscape", directoryHint: .isDirectory)
        .appending(path: "Autosave", directoryHint: .isDirectory))

    static let sceneFileName = "Scene.foldscape"
    static let sourceFileName = "Source.json"

    /// What a backup holds: the changes and the scene file they were made to (nil: never saved,
    /// a preset, or a picture opened as a scene).
    struct Backup: Equatable {
        var contents: SceneFile.Contents
        var file: URL?
    }

    private struct Source: Codable {
        var file: URL?
    }

    private var sceneURL: URL { folder.appending(path: Self.sceneFileName) }
    private var sourceURL: URL { folder.appending(path: Self.sourceFileName) }

    func write(_ backup: Backup) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let contents = backup.contents
        try SceneFile.data(for: contents.scene, mixer: contents.mixer, timeline: contents.timeline)
            .write(to: sceneURL, options: .atomic)
        try JSONEncoder().encode(Source(file: backup.file)).write(to: sourceURL, options: .atomic)
    }

    /// The backup left behind, or nil when there is none or it can't be read (then it is of no use,
    /// and `remove()` clears it). A missing or damaged note only loses which file it belonged to.
    func read() -> Backup? {
        guard let data = try? Data(contentsOf: sceneURL),
              let contents = try? SceneFile.contents(from: data) else { return nil }
        let source = (try? Data(contentsOf: sourceURL)).flatMap { try? JSONDecoder().decode(Source.self, from: $0) }
        return Backup(contents: contents, file: source?.file)
    }

    /// True when a backup file is there, readable or not.
    var exists: Bool { FileManager.default.fileExists(atPath: sceneURL.path) }

    func remove() {
        try? FileManager.default.removeItem(at: sceneURL)
        try? FileManager.default.removeItem(at: sourceURL)
    }
}
