import AppKit

/// The crash backup (step 27b, `Autosave`): unsaved changes are written to Application Support
/// every `autosaveInterval`, a clean quit deletes them (`AppDelegate.applicationWillTerminate`),
/// and a backup found at launch is offered back. Save, Open and the window's dot are unchanged.
extension AppState {
    /// At most this much work is lost in a crash (owner chose 15 s, 2026-12-01). Writing the
    /// scene file takes well under a millisecond; an unchanged scene isn't written.
    static let autosaveInterval: Duration = .seconds(15)

    /// Starts backing up to `autosave`, after offering back what an unclean quit left there.
    func startAutosaving(to autosave: Autosave) {
        self.autosave = autosave
        offerBackup()
        autosaveTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.autosaveInterval)
                guard let self else { return }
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
        // As Save writes it (`AppState+Files.write`): with keys, `scene` is the picture at the cursor.
        let backup = Autosave.Backup(contents: SceneFile.Contents(scene: scene, mixer: mixer, timeline: timeline),
                                     file: fileURL)
        guard backup != backedUp else { return }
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
            autosave.remove()  // damaged or from a newer Foldscape: nothing to offer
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
        if alert.runModal() == .alertFirstButtonReturn {
            restore(backup)
        } else {
            autosave.remove()
        }
    }

    /// Puts the backup in the window as unsaved changes to its file: the dot shows, Save writes to
    /// the file (or asks where, if it had none), and Undo goes back to the file as saved.
    func restore(_ backup: Autosave.Backup) {
        if let file = backup.file, let saved = try? SceneFile.contents(from: Data(contentsOf: file)) {
            load(saved.scene, mixer: saved.mixer, timeline: saved.timeline, from: file,
                 actionName: "Open Scene", countsAsSaved: true)
        }
        // `load` counts a scene loaded onto a saved one as saved; these changes are not.
        let saved = (savedScene, savedMixer, savedTimeline)
        let contents = backup.contents
        // A file that has gone keeps no name: Save asks where rather than recreating it unseen.
        let file = backup.file.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
        load(contents.scene, mixer: contents.mixer, timeline: contents.timeline, from: file,
             actionName: "Restore Unsaved Changes")
        (savedScene, savedMixer, savedTimeline) = saved
        // The loads above marked saved, which removed the backup: write it again at once, so a
        // second crash before the next tick still finds it.
        backUpIfNeeded()
    }
}
