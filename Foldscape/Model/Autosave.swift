import Foundation

/// The crash backup (step 27b): while there are unsaved changes, the app writes them here every
/// so often (`AppState+Autosave`), and a clean quit deletes them. So a backup found at launch means
/// the app didn't quit cleanly (a crash, Force Quit, power cut), and its changes are offered back.
///
/// Three files in one folder:
/// - `Scene.foldscape`: scene, mixer and timeline, an ordinary scene file (`SceneFile`);
/// - `Source.json`: the file those changes belong to, so Save after restoring writes there.
///   Written second, so a backup whose scene is newer than its note can only name an older file
///   when both were changed at once, and then only until the next write;
/// - `Owner.json`: which running copy of the app the folder belongs to. A second copy (`open -n`, a
///   Debug build beside the installed app) finds it and backs up to `Autosave 2` beside it
///   (`forThisCopy`), so it neither takes the first copy's live backup for a crash nor deletes it.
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
    static let ownerFileName = "Owner.json"

    /// A running copy of the app: its process number and when it started, since macOS gives an
    /// old number to a new process.
    struct Owner: Codable, Equatable {
        var process: Int32
        /// Microseconds since 1970, as the system records it.
        var started: Int64

        static let current = Owner(process: getpid(), started: startTime(of: getpid()) ?? 0)

        var isRunning: Bool { Self.startTime(of: process) == started }

        /// When process `process` started; nil when there is no such process.
        private static func startTime(of process: Int32) -> Int64? {
            var query = [CTL_KERN, KERN_PROC, KERN_PROC_PID, process]
            var info = kinfo_proc()
            var size = MemoryLayout<kinfo_proc>.stride
            guard sysctl(&query, UInt32(query.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
            let time = info.kp_proc.p_un.__p_starttime
            return Int64(time.tv_sec) * 1_000_000 + Int64(time.tv_usec)
        }
    }

    /// The backup folder this copy of the app uses: `first`, or the next of `Autosave 2`, `Autosave
    /// 3`… that no other running copy has. One with a backup left by a crash comes before an empty
    /// one, so what a second copy left is offered too. `isRunning` is replaced in tests.
    static func forThisCopy(from first: Autosave = .standard,
                            isRunning: (Owner) -> Bool = { $0.isRunning }) -> Autosave {
        let name = first.folder.lastPathComponent, parent = first.folder.deletingLastPathComponent()
        let all = [first] + (2...9).map { number in
            Autosave(folder: parent.appending(path: "\(name) \(number)", directoryHint: .isDirectory))
        }
        let free = all.filter { autosave in
            guard let owner = autosave.owner, owner != .current else { return true }
            return !isRunning(owner)
        }
        return free.first(where: \.exists) ?? free.first ?? first
    }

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
    private var ownerURL: URL { folder.appending(path: Self.ownerFileName) }

    /// The copy of the app that last claimed the folder, running or not.
    private var owner: Owner? {
        (try? Data(contentsOf: ownerURL)).flatMap { try? JSONDecoder().decode(Owner.self, from: $0) }
    }

    /// Whether the folder is marked as this copy's.
    var isClaimed: Bool { owner == .current }

    /// Marks the folder as this running copy's. The mark stays when the backup is removed.
    func claim() throws {
        guard !isClaimed else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(Owner.current).write(to: ownerURL, options: .atomic)
    }

    /// Gives the folder up, at a clean quit. (After a crash the mark names a process that is gone.)
    func release() {
        if isClaimed { try? FileManager.default.removeItem(at: ownerURL) }
    }

    func write(_ backup: Backup) throws {
        try claim()
        try SceneFile.data(for: backup.contents).write(to: sceneURL, options: .atomic)
        try JSONEncoder().encode(Source(file: backup.file)).write(to: sourceURL, options: .atomic)
    }

    /// The backup left behind, or nil when there is none or it can't be read (then `moveAside()`
    /// makes room for the next one). A missing or damaged note only loses which file it belonged to.
    func read() -> Backup? {
        guard let data = try? Data(contentsOf: sceneURL),
              let contents = try? SceneFile.contents(from: data) else { return nil }
        let source = (try? Data(contentsOf: sourceURL)).flatMap { try? JSONDecoder().decode(Source.self, from: $0) }
        return Backup(contents: contents, file: source?.file)
    }

    /// True when a backup file is there, readable or not.
    var exists: Bool { FileManager.default.fileExists(atPath: sceneURL.path) }

    /// How many unreadable backups are kept: enough to get one back, without piling up.
    static let unreadableKept = 2
    private static let unreadablePrefix = "Unreadable "

    /// Moves a backup that can't be read into its own dated folder beside it, and removes the older
    /// ones past `unreadableKept`. Never deleted at once: a newer Foldscape may have written it,
    /// and can still open it. Returns the scene file's new place.
    func moveAside(at date: Date = .now) throws -> URL {
        let fileManager = FileManager.default
        let aside = folder.appending(path: RenderFileName.stem("Unreadable", at: date), directoryHint: .isDirectory)
        try fileManager.createDirectory(at: aside, withIntermediateDirectories: true)
        let scene = aside.appending(path: Self.sceneFileName)
        try fileManager.moveItem(at: sceneURL, to: scene)
        try? fileManager.moveItem(at: sourceURL, to: aside.appending(path: Self.sourceFileName))
        // The names start with the date, so sorted by name they are in order.
        let names = try fileManager.contentsOfDirectory(atPath: folder.path)
            .filter { $0.hasPrefix(Self.unreadablePrefix) }.sorted()
        for name in names.dropLast(Self.unreadableKept) {
            try? fileManager.removeItem(at: folder.appending(path: name))
        }
        return scene
    }

    func remove() {
        try? FileManager.default.removeItem(at: sceneURL)
        try? FileManager.default.removeItem(at: sourceURL)
    }
}
