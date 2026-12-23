import AppKit

/// The crash backup (step 27b, `Autosave`): unsaved changes are written to Application Support
/// every `autosaveInterval`, a clean quit deletes them (`AppDelegate.applicationWillTerminate`),
/// and a backup found at launch is offered back. Save, Open and the window's dot are unchanged.
extension AppState {
    /// At most this much work is lost in a crash (owner chose 15 s, 2026-12-01). Writing the
    /// scene file takes well under a millisecond; an unchanged scene isn't written.
    static let autosaveInterval: Duration = .seconds(15)

    /// Starts backing up to `autosave`, after offering back what an unclean quit left there.
    func startAutosaving(to autosave: Autosave, interval: Duration = AppState.autosaveInterval) {
        autosaveTask?.cancel()
        self.autosave = autosave
        try? autosave.claim()  // before the question, which can stay open: another copy mustn't ask it too
        offerBackup()
        autosaveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: interval)
                } catch {
                    return
                }
                guard !Task.isCancelled, let self else { return }
                backUpIfNeeded()
            }
        }
    }

    /// Writes the unsaved changes if they differ from the last backup; with nothing unsaved
    /// (saved, or undone back to the file) the backup goes, so a crash then offers nothing.
    func backUpIfNeeded() {
        guard let autosave else { return }
        guard hasUnsavedChanges else {
            if backedUp != nil { removeBackup() }
            return
        }
        let backup = Autosave.Backup(contents: fileContents, file: fileURL)
        // The folder no longer marked as ours was deleted or taken over: the backup went with it.
        guard backup != backedUp || !autosave.isClaimed else { return }
        do {
            try autosave.write(backup)
            backedUp = backup
        } catch {
            // Quietly: a backup that can't be written must not interrupt the work. Tried again next time.
            print("Autosave failed: \(error.localizedDescription)")
        }
    }

    /// Nothing left to recover: after a save or open (`markSaved`), or a clean quit, where the
    /// user has answered "Save changes?".
    func removeBackup() {
        autosave?.remove()
        backedUp = nil
    }

    /// A backup at launch means the last run didn't quit cleanly: ask whether to restore it.
    private func offerBackup() {
        guard let autosave, autosave.exists else { return }
        guard let backup = autosave.read() else {
            tellAboutUnreadableBackup(movedTo: try? autosave.moveAside())
            return
        }
        let alert = NSAlert()
        alert.messageText = if let file = backup.file {
            "Foldscape quit unexpectedly. Restore your unsaved changes to “\(file.deletingPathExtension().lastPathComponent)”?"
        } else {
            "Foldscape quit unexpectedly. Restore your unsaved scene?"
        }
        alert.informativeText = "They were saved automatically shortly before Foldscape quit. "
            + "If you don’t restore them, they’re deleted."
        alert.addButton(withTitle: "Restore")          // the default: Return restores
        alert.addButton(withTitle: "Don’t Restore")
        alert.buttons[1].hasDestructiveAction = true
        if ControlAlert.run(alert) == .alertFirstButtonReturn {
            restore(backup)
        } else {
            autosave.remove()
        }
    }

    /// Once: moved aside, the backup isn't found at the next launch.
    private func tellAboutUnreadableBackup(movedTo url: URL?) {
        let alert = NSAlert()
        alert.messageText = "Foldscape quit unexpectedly, and its backup of your unsaved changes can’t be read."
        alert.informativeText = "It may be damaged, or from a newer version of Foldscape, which may be able to open it. "
        if let url {
            alert.informativeText += "It was kept as “\((url.path as NSString).abbreviatingWithTildeInPath)”."
        } else {
            alert.informativeText += "It couldn’t be moved to a safe place, so the next backup will replace it."
        }
        alert.addButton(withTitle: "OK")
        if url != nil { alert.addButton(withTitle: "Show in Finder") }
        if ControlAlert.run(alert) == .alertSecondButtonReturn, let url {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    /// Puts the backup in the window as unsaved changes to its file: the dot shows, Save writes to
    /// the file (or asks where, if it had none), and Undo goes back to the file as saved.
    func restore(_ backup: Autosave.Backup) {
        // A file that has gone keeps no name: Save asks where rather than recreating it unseen.
        // Nor does one with a damaged part, in the file or the backup: Save would write over the
        // file without it (`SceneFile.LeftOut`, as Open does).
        let fileContents = backup.file.flatMap { try? SceneFile.contents(from: Data(contentsOf: $0)) }
        let file = backup.contents.leftOut.isEmpty && fileContents?.leftOut.isEmpty == true ? backup.file : nil
        if let file, let fileContents {
            load(fileContents.scene, mixer: fileContents.mixer, timeline: fileContents.timeline,
                 cameraSlots: fileContents.cameraSlots, from: file,
                 actionName: "Open Scene", countsAsSaved: true)
        }
        // `load` counts a scene loaded onto a saved one as saved; these changes are not.
        let saved = savedDocument
        let contents = backup.contents
        load(contents.scene, mixer: contents.mixer, timeline: contents.timeline,
             cameraSlots: contents.cameraSlots, from: file,
             actionName: "Restore Unsaved Changes")
        savedDocument = saved
        // The loads above marked saved, which removed the backup: write it again at once, so a
        // second crash before the next tick still finds it.
        backUpIfNeeded()
    }
}
