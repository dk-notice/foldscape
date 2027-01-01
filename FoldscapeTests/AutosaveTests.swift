import Foundation
import Testing
@testable import Foldscape

/// The crash backup (step 27b): what is written, when, and what restoring it does. Each test
/// uses its own temporary folder, removed when the test is over (a class for that: a struct
/// has no `deinit`, and until 2027-01-01 eleven of the tests left their folder behind). The
/// launch question is an alert, checked on screen.
@Suite(.tags(.model))
@MainActor
final class AutosaveTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "AutosaveTests-\(UUID().uuidString)")
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
        state.autosave = Autosave(folder: folder)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    private var autosave: Autosave { Autosave(folder: folder) }

    private func editScale(to scale: Double = 2.5) {
        state.setScale(scale, asOneEventIn: undoManager)
    }

    /// A scene file in the temp folder, saved as the app saves it.
    private func savedFile(_ scene: SceneModel) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "Saved.foldscape")
        try SceneFile.data(for: scene).write(to: url)
        return url
    }

    @Test func roundTripKeepsContentsAndFile() throws {
        var timeline = Timeline()
        timeline.length = 7
        let backup = Autosave.Backup(
            contents: SceneFile.Contents(scene: SceneModelTests.edited, timeline: timeline),
            file: URL(filePath: "/Users/someone/Scenes/Spiky.foldscape"))
        try autosave.write(backup)
        #expect(autosave.read() == backup)
        autosave.remove()
        #expect(autosave.read() == nil)
        #expect(autosave.exists == false)
    }

    @Test func nothingUnsavedWritesNothing() {
        state.backUpIfNeeded()
        #expect(autosave.exists == false)
    }

    @Test func unsavedChangesAreWritten() {
        editScale()
        state.backUpIfNeeded()
        #expect(autosave.read()?.contents.scene == state.scene)
    }

    /// Saving leaves nothing to recover, so the backup goes at once: a crash right after a save
    /// must not offer changes older than the file.
    @Test func savingRemovesTheBackup() {
        editScale()
        state.backUpIfNeeded()
        state.markSaved()
        #expect(autosave.exists == false)
    }

    /// Undoing back to the file also leaves nothing unsaved; the next tick removes the backup.
    @Test func undoingBackToTheFileRemovesTheBackup() {
        editScale()
        state.backUpIfNeeded()
        undoManager.undo()
        state.backUpIfNeeded()
        #expect(autosave.exists == false)
    }

    @Test func unchangedSceneIsNotWrittenAgain() throws {
        editScale()
        state.backUpIfNeeded()
        autosave.remove()  // a second write would bring it back
        state.backUpIfNeeded()
        #expect(autosave.exists == false)
        editScale(to: 2.6)
        state.backUpIfNeeded()
        #expect(autosave.exists)
    }

    /// Restored changes are unsaved changes to their file: the dot shows, Save writes there,
    /// and Undo goes back to the file as saved.
    @Test func restoreBringsChangesBackUnsaved() throws {
        let file = try savedFile(SceneModel())
        var changed = SceneModel()
        changed.fractal.scale = 2.5
        state.restore(Autosave.Backup(contents: SceneFile.Contents(scene: changed), file: file))
        #expect(state.scene.fractal == changed.fractal)
        #expect(state.fileURL == file)
        #expect(state.hasUnsavedChanges)
        // Still backed up, in case of a second crash before the next tick.
        #expect(autosave.read() == Autosave.Backup(contents: SceneFile.Contents(scene: state.scene), file: file))
        undoManager.undo()
        #expect(state.hasUnsavedChanges == false)
    }

    @Test func restoreWithoutAFileIsUntitledAndUnsaved() {
        var changed = SceneModel()
        changed.fractal.scale = 2.5
        state.restore(Autosave.Backup(contents: SceneFile.Contents(scene: changed), file: nil))
        #expect(state.fileURL == nil)
        #expect(state.hasUnsavedChanges)
    }

    /// A file deleted since: Save must ask where rather than quietly recreate it.
    @Test func restoreForAMissingFileForgetsIt() {
        var changed = SceneModel()
        changed.fractal.scale = 2.5
        let gone = folder.appending(path: "Gone.foldscape")
        state.restore(Autosave.Backup(contents: SceneFile.Contents(scene: changed), file: gone))
        #expect(state.fileURL == nil)
        #expect(state.hasUnsavedChanges)
    }

    /// A file damaged since it was opened, or a backup with a damaged key: Save must ask where,
    /// or it would write over the file without the damaged part (`DamagedFileTests`).
    @Test func restoreWithADamagedPartForgetsTheFile() throws {
        var changed = SceneModel()
        changed.fractal.scale = 2.5
        let file = try savedFile(SceneModel())
        var damagedBackup = SceneFile.Contents(scene: changed)
        damagedBackup.leftOut.timelineKeys = 1
        state.restore(Autosave.Backup(contents: damagedBackup, file: file))
        #expect(state.fileURL == nil)
        #expect(state.hasUnsavedChanges)

        try DamagedFileTests.fileWithOneDamagedKey().write(to: file)
        state.restore(Autosave.Backup(contents: SceneFile.Contents(scene: changed), file: file))
        #expect(state.fileURL == nil)
    }

    @Test func damagedBackupReadsAsNone() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: folder.appending(path: Autosave.sceneFileName))
        #expect(autosave.exists)
        #expect(autosave.read() == nil)
    }

    /// A backup from a newer Foldscape isn't thrown away: it moves out of the next backup's way,
    /// unchanged, and only the newest few are kept.
    @Test func anUnreadableBackupIsMovedAsideNotDeleted() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        func leaveUnreadable(_ text: String, day: Double) throws -> URL {
            try Data(text.utf8).write(to: folder.appending(path: Autosave.sceneFileName))
            return try autosave.moveAside(at: Date(timeIntervalSince1970: day * 86_400))
        }
        let first = try leaveUnreadable("first", day: 20_000)
        #expect(autosave.exists == false)
        #expect(try Data(contentsOf: first) == Data("first".utf8))
        editScale()
        state.backUpIfNeeded()
        state.markSaved()  // removes the new backup, not the old one
        #expect(FileManager.default.fileExists(atPath: first.path))

        let later = try (1...Autosave.unreadableKept).map { try leaveUnreadable("later", day: 20_000 + Double($0)) }
        #expect(FileManager.default.fileExists(atPath: first.path) == false)
        #expect(later.allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
    }

    /// Two copies of the app: the second leaves the first one's live backup alone and backs up
    /// beside it. Once the first is no longer running, its backup is a crash's, offered as usual.
    @Test func aSecondRunningCopyKeepsAwayFromTheFirstOnesBackup() throws {
        let second = folder.deletingLastPathComponent().appending(path: folder.lastPathComponent + " 2")
        defer { for url in [folder, second] { try? FileManager.default.removeItem(at: url) } }
        // The first copy's backup, marked as another process's.
        editScale()
        state.backUpIfNeeded()
        let other = Autosave.Owner(process: 1, started: 1)
        try JSONEncoder().encode(other).write(to: folder.appending(path: Autosave.ownerFileName))

        let mine = Autosave.forThisCopy(from: autosave) { $0 == other }
        #expect(mine.folder.lastPathComponent == second.lastPathComponent)
        #expect(mine.exists == false)  // nothing to offer
        try mine.write(Autosave.Backup(contents: SceneFile.Contents(scene: SceneModelTests.edited)))
        mine.remove()
        mine.release()
        #expect(autosave.read()?.contents.scene == state.scene)

        let afterCrash = Autosave.forThisCopy(from: autosave) { _ in false }
        #expect(afterCrash.folder.lastPathComponent == folder.lastPathComponent && afterCrash.exists)
    }

    /// A crash of the second copy leaves its backup in the second folder: the next launch finds it.
    @Test func aBackupLeftInTheSecondFolderIsFound() throws {
        let second = Autosave(folder: folder.deletingLastPathComponent().appending(path: folder.lastPathComponent + " 2"))
        defer { try? FileManager.default.removeItem(at: second.folder) }
        try second.write(Autosave.Backup(contents: SceneFile.Contents(scene: SceneModelTests.edited)))
        #expect(Autosave.forThisCopy(from: autosave) { _ in false }.exists)
    }

    /// The system's own answer: this process runs; one that started at another time is a stranger
    /// with a reused number.
    @Test func anOwnerIsRunningOnlyAsTheSameProcess() {
        let current = Autosave.Owner.current
        #expect(current.isRunning)
        #expect(!Autosave.Owner(process: current.process, started: current.started - 1).isRunning)
    }

    /// The backup folder deleted under a running copy comes back at the next tick, without an edit.
    @Test func aBackupWhoseFolderIsGoneIsWrittenAgain() throws {
        editScale()
        state.backUpIfNeeded()
        try FileManager.default.removeItem(at: folder)
        state.backUpIfNeeded()
        #expect(autosave.exists)
    }

    /// Cancelling the autosave loop during a clean quit must not wake up and recreate the backup
    /// right after `removeBackup()`.
    @Test func cancellingAutosaveDoesNotRecreateBackup() async {
        editScale()
        state.startAutosaving(to: autosave, interval: .seconds(60))
        await Task.yield()
        state.autosaveTask?.cancel()
        state.removeBackup()
        await state.autosaveTask?.value
        #expect(autosave.exists == false)
    }

    /// Automated launches (`--control` or Xcode's test host) must skip crash-backup recovery and
    /// writing so they neither stall on a modal `NSAlert` nor touch a real session's backup.
    @Test func autosaveIsSkippedUnderControlAndTestHost() {
        #expect(AppDelegate.shouldStartAutosaving(controlSocketPath: nil, environment: [:]))
        #expect(AppDelegate.shouldStartAutosaving(controlSocketPath: "/tmp/foldscape.sock", environment: [:]) == false)
        #expect(AppDelegate.shouldStartAutosaving(
            controlSocketPath: nil,
            environment: ["XCTestConfigurationFilePath": "/tmp/Foldscape.xctestconfiguration"]
        ) == false)
        #expect(AppDelegate.shouldStartAutosaving(
            controlSocketPath: nil,
            environment: ["FOLDSCAPE_ORBIT_BENCHMARK": "8"]
        ) == false)
    }
}
