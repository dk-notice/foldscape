import AppKit
import UniformTypeIdentifiers

extension UTType {
    /// A Foldscape scene: `.foldscape`, JSON inside (`SceneFile`). Declared in Foldscape-Info.plist,
    /// so Finder opens these files in Foldscape. Scenes saved before step 12c are `.json`; they still open.
    nonisolated static let foldscapeScene = UTType(exportedAs: "io.github.dk-notice.foldscape.scene")
}

/// Opening and saving scene files, the Mac way (step 12c): File → Open Recent, the unsaved-changes
/// dot (`hasUnsavedChanges`) and "Save changes?" before work would be lost. `FileMenu`, Finder
/// opens (`AppDelegate`) and quitting (`AppDelegate`) all come through here.
///
/// Not a document app (`DocumentGroup`): that means one window per file, and the renderer is built
/// around one window. So no version history; a crash backup instead (step 27b, `AppState+Autosave`).
extension AppState {
    /// Anything that would be lost by quitting now: the scene (camera included: it's saved in the
    /// file, plus any camera move waiting for its mouse-wheel commit), the mixer or the timeline
    /// differs from what was last opened or saved. Not the cursor: where it is is a viewing choice.
    var hasUnsavedChanges: Bool {
        if document != savedDocument { return true }
        if movingCamera != nil, !usesCustomCamera {
            return document.editing(scene, at: currentTime, autoKey: autoKey) != savedDocument
        }
        return false
    }

    func markSaved() {
        savedDocument = document
        // A crash backup now holds changes older than (or the same as) what counts as saved.
        removeBackup()
    }

    /// The file's name for the window title and questions: "Untitled" before it's saved.
    var displayName: String { fileURL?.deletingPathExtension().lastPathComponent ?? "Untitled" }

    // MARK: New & Open

    /// Resets the workspace to a fresh default scene; asks "Save changes?" first. File → New Scene (⌘N).
    func newSceneAfterAsking() {
        guard confirmDiscardingChanges() else { return }
        resetToNewScene()
    }

    /// Resets the scene, camera, mixer, timeline, file link, and transient viewing modes back to a
    /// clean default `Untitled` workspace without closing the window. Pinned snapshots stay saved
    /// for the session (the strip simply collapses out of the way).
    func resetToNewScene() {
        setCleanCanvas(false, showNotice: false)
        load(SceneModel(), mixer: Mixer(), timeline: Timeline(), cameraSlots: CameraSlots(), from: nil,
             actionName: "New Scene", countsAsSaved: true)
        showsPinsStrip = false
        selectedRow = .allKeys
        showsOnlyAnimated = false
        setCustomCamera(false)
        clearUnkeyedPreview()
        moveTarget = .camera
        selectedLight = .sun
        solosLight = false
        debugView = .shaded
        clearViewportNotice()
        closeVariations()
    }

    /// Asks where, then opens; "Save changes?" first. File → Open….
    func openWithPanel() {
        guard confirmDiscardingChanges() else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.foldscapeScene, .json, .png, .heic]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        open(url)
    }

    /// Opens a file chosen from Open Recent or in Finder; "Save changes?" first.
    func openAfterAsking(_ url: URL) {
        guard confirmDiscardingChanges() else { return }
        open(url)
    }

    /// Loads a scene file (scene, mixer, timeline) or a Foldscape picture (its scene replaces end A and
    /// keeps B, like a preset). As one undo step, so an open by mistake can be undone too.
    private func open(_ url: URL) {
        do {
            if ["png", "heic"].contains(url.pathExtension.lowercased()) {
                // A picture isn't a scene file: Save must ask where to save, not write JSON over it.
                load(try SceneFile.scene(fromImageAt: url), from: nil, actionName: "Open Scene", countsAsSaved: true)
            } else {
                let contents = try SceneFile.contents(from: Data(contentsOf: url))
                load(contents, from: url)
                if !contents.leftOut.isEmpty { tellAboutLeftOut(contents.leftOut, in: url) }
            }
            noteRecentFile(url)
        } catch {
            FileMenu.showError("Couldn't open “\(url.lastPathComponent)”.", error)
        }
    }

    /// Loads a scene file's contents. When part of it was damaged and left out, the window
    /// doesn't take the file's name: Save then asks where, as for a picture, so it can't write
    /// over the file and lose that part for good. Internal (not private) for the tests.
    func load(_ contents: SceneFile.Contents, from url: URL) {
        load(contents.scene, mixer: contents.mixer, timeline: contents.timeline,
             cameraSlots: contents.cameraSlots,
             from: contents.leftOut.isEmpty ? url : nil, actionName: "Open Scene", countsAsSaved: true)
    }

    private func tellAboutLeftOut(_ leftOut: SceneFile.LeftOut, in url: URL) {
        let alert = NSAlert()
        alert.messageText = "Part of “\(url.deletingPathExtension().lastPathComponent)” couldn't be read."
        alert.informativeText = leftOut.sentence + " The rest opened as usual. Save will ask for a new name, so the original file stays as it is."
        alert.runModal()
    }

    // MARK: Save

    /// What Save and the crash backup write: the one place the window's document becomes a
    /// file's contents (`EveryDocumentPartTests` checks a new document part gets here). With keys,
    /// `scene` is the picture at the cursor; opened again it becomes the live scene, which gives
    /// the settings of tracks with no keys.
    var fileContents: SceneFile.Contents {
        var saved = document.scene(at: currentTime)
        if !usesCustomCamera, let movingCamera { saved.camera = movingCamera }
        return SceneFile.Contents(scene: saved, mixer: mixer, timeline: timeline, cameraSlots: cameraSlots)
    }

    /// Writes to the current file, or asks where. False if nothing was saved (cancelled or failed).
    @discardableResult func save() -> Bool {
        commitMovingCamera()
        commitMovingLight()
        commitMovingPlacement()
        return if let fileURL { write(to: fileURL) } else { saveAs() }
    }

    @discardableResult func saveAs() -> Bool {
        commitMovingCamera()
        commitMovingLight()
        commitMovingPlacement()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.foldscapeScene]
        panel.nameFieldStringValue = displayName + ".foldscape"
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        return write(to: url)
    }

    private func write(to url: URL) -> Bool {
        do {
            try writeFile(to: url)
            return true
        } catch {
            FileMenu.showError("Couldn't save “\(url.lastPathComponent)”.", error)
            return false
        }
    }

    /// Writes the current document to `url` without showing a modal alert on failure.
    func writeFile(to url: URL) throws {
        commitMovingCamera()
        commitMovingLight()
        commitMovingPlacement()
        try SceneFile.data(for: fileContents).write(to: url, options: .atomic)
        fileURL = url
        markSaved()
        noteRecentFile(url)
    }

    private nonisolated enum LoadedControlFile: Sendable {
        case image(SceneModel)
        case document(SceneFile.Contents)
    }

    /// Opens a scene file or Foldscape picture without modal alerts (for the control channel),
    /// reading and decoding off the main thread. Returns an optional warning sentence if damaged
    /// parts were left out.
    func openFileFromControl(_ url: URL) async throws -> String? {
        let ext = url.pathExtension.lowercased()
        guard ["foldscape", "json", "png", "heic"].contains(ext) else {
            throw ControlError("open path must end with .foldscape, .json, .png, or .heic")
        }
        let loaded = try await Self.readControlFile(at: url, extension: ext)
        switch loaded {
        case .image(let scene):
            load(scene, from: nil, actionName: "Open Scene", countsAsSaved: true)
            noteRecentFile(url)
            return nil
        case .document(let contents):
            load(contents, from: url)
            noteRecentFile(url)
            return contents.leftOut.isEmpty ? nil : contents.leftOut.sentence
        }
    }

    @concurrent
    nonisolated private static func readControlFile(at url: URL, extension ext: String) async throws -> LoadedControlFile {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey])
        guard values.isRegularFile == true else {
            throw ControlError("not a regular file")
        }
        if ext == "png" || ext == "heic" {
            return .image(try SceneFile.scene(fromImageAt: url))
        }
        return .document(try SceneFile.contents(from: Data(contentsOf: url)))
    }

    // MARK: Save changes?

    /// What to do with unsaved changes before they'd be lost.
    enum UnsavedChoice { case save, discard, cancel }

    /// The standard question, Save / Cancel / Don't Save; nil when there's nothing unsaved.
    func askAboutUnsavedChanges() -> UnsavedChoice? {
        commitMovingCamera()
        commitMovingLight()
        commitMovingPlacement()
        guard hasUnsavedChanges else { return nil }
        let alert = NSAlert()
        alert.messageText = "Do you want to save the changes to “\(displayName)”?"
        alert.informativeText = "Your changes will be lost if you don’t save them."
        alert.addButton(withTitle: "Save")             // the default: Return saves
        alert.addButton(withTitle: "Cancel")           // Escape
        alert.addButton(withTitle: "Don’t Save")
        alert.buttons[2].hasDestructiveAction = true
        switch alert.runModal() {
        case .alertFirstButtonReturn: return .save
        case .alertThirdButtonReturn: return .discard
        default: return .cancel
        }
    }

    /// True when it's fine to replace the scene: nothing unsaved, the user saved it (a cancelled
    /// or failed save counts as no), or chose Don't Save.
    func confirmDiscardingChanges() -> Bool {
        switch askAboutUnsavedChanges() {
        case nil, .discard: true
        case .save: save()
        case .cancel: false
        }
    }

    // MARK: Open Recent

    /// macOS keeps the list (`NSDocumentController`), so it also shows in the Dock icon's menu.
    /// It only records file types the app declares (Foldscape-Info.plist).
    func reloadRecentFiles() {
        recentFiles = NSDocumentController.shared.recentDocumentURLs
    }

    private func noteRecentFile(_ url: URL) {
        guard recordsRecentFiles else { return }
        onNoteRecentFile(url)
        reloadRecentFiles()
    }

    func clearRecentFiles() {
        guard recordsRecentFiles else {
            recentFiles = []
            return
        }
        NSDocumentController.shared.clearRecentDocuments(nil)
        reloadRecentFiles()
    }
}
