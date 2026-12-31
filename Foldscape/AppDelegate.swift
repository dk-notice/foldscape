import AppKit

/// macOS apps normally keep running after their last window closes. Foldscape has a single
/// window, so closing it means "I'm done": quit instead of lingering in the Dock (a close goes
/// through Quit, `CloseGuard`). Quitting asks first when work would be lost: a running final render
/// (it can take hours), then unsaved changes. Nothing happens until both are answered, and a Cancel
/// at either keeps everything as it was.
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The app's state, handed over when the window appears. A file opened from Finder before
    /// then (the app launched by opening it) waits for it, and for the question about a crash
    /// backup (step 27b), so a restored backup gets "Save changes?" before the file replaces it.
    var state: AppState? {
        didSet {
            guard let state, oldValue == nil else { return }
            // A turn later: the question is an alert, not to be run inside a view update.
            // Skip autosave recovery/writing under `--control` or Xcode test-host runs so
            // automated runs neither hang on a restore alert nor overwrite/delete a real
            // session's crash backup.
            DispatchQueue.main.async { [self] in
                if Self.shouldStartAutosaving(
                    controlSocketPath: ControlChannel.launchSocketPath(),
                    environment: ProcessInfo.processInfo.environment
                ) {
                    state.startAutosaving(to: .forThisCopy())
                }
                isReady = true
                state.requestBenchmarkQuit = { [weak self] in
                    self?.finishAutomatedQuit()
                }
                openPendingFile()
                startControlChannelIfRequested(for: state)
            }
        }
    }

    /// True for interactive launches; false under `--control`, `FOLDSCAPE_ORBIT_BENCHMARK`, or
    /// Xcode's test host so automated runs never stall on a crash-backup `NSAlert` or touch a
    /// real session's `Autosave/` folder.
    nonisolated static func shouldStartAutosaving(
        controlSocketPath: String?,
        environment: [String: String]
    ) -> Bool {
        controlSocketPath == nil
            && environment["XCTestConfigurationFilePath"] == nil
            && !OrbitBenchmarkRequest.isRequested(in: environment)
    }
    private var isReady = false
    private var pendingFile: URL?
    private var controlChannel: ControlChannel?
    private var isAutomatedQuit = false
    private var pendingControlQuit = false

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// One window, so no window tabs (and no Show Tab Bar in the View menu).
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    /// Bare keys that only fire when no text field is focused in the main window (not a sheet or
    /// alert): Space plays/pauses the timeline, 1–4 recall Camera Memory Slots, and Tab toggles
    /// Clean Canvas.
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard !event.isARepeat,
                  event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
                  let state = self?.state,
                  let window = NSApp.keyWindow, window.attachedSheet == nil, window.isMainWindow,
                  !(window.firstResponder is NSText) else { return event }
            if event.charactersIgnoringModifiers == " ", state.canPlay {
                // Nothing is being typed here; waiting anyway keeps every move on one path.
                FileMenu.afterEditing { state.togglePlayback() }
                return nil
            }
            if (event.keyCode == 48 || event.charactersIgnoringModifiers == "\t"),
               !state.workspace.showsViewportQuality, !state.workspace.showsShortcuts, !state.workspace.showsUndoHistory {
                FileMenu.afterEditing { state.workspace.toggleCleanCanvas() }
                return nil
            }
            if let key = event.charactersIgnoringModifiers, key.count == 1,
               let digit = Int(key), (1...CameraSlots.count).contains(digit) {
                FileMenu.afterEditing { state.recallCameraSlot(digit - 1) }
                return nil
            }
            return event
        }
    }

    /// A scene double-clicked in Finder, dropped on the Dock icon or picked from the Dock's recent
    /// files: opened into the one window ("Save changes?" first). Several at once: only the last
    /// would stay, so only that one is opened.
    func application(_ application: NSApplication, open urls: [URL]) {
        pendingFile = urls.last
        openPendingFile()
    }

    private func openPendingFile() {
        guard isReady, let state, let url = pendingFile else { return }
        pendingFile = nil
        FileMenu.afterEditing { state.openAfterAsking(url) }
    }

    /// Quitting cleanly: "Save changes?" has been answered, so the crash backup has no more use.
    func applicationWillTerminate(_ notification: Notification) {
        controlChannel?.close()
        controlChannel = nil
        state?.autosaveTask?.cancel()
        state?.removeBackup()
        state?.autosave?.release()
        state?.cleanupEphemeralDefaults()
    }

    /// Starts the optional `--control` UNIX socket listener if requested at launch.
    private func startControlChannelIfRequested(for state: AppState) {
        guard controlChannel == nil, let socketPath = ControlChannel.launchSocketPath() else { return }
        state.requestControlQuit = { [weak self] in
            self?.pendingControlQuit = true
        }
        do {
            controlChannel = try ControlChannel(
                path: socketPath,
                onReplyWritten: { [weak self] line in
                    guard line.trimmingCharacters(in: .whitespacesAndNewlines) == "quit" else { return }
                    ControlAlert.scheduleOnMainRunLoop { self?.finishControlQuitIfPending() }
                }
            ) { line in
                await state.respondToControl(line)
            }
            FileHandle.standardError.write(Data("Foldscape control channel listening at \(socketPath)\n".utf8))
        } catch {
            FileHandle.standardError.write(Data("Foldscape control channel failed: \(error)\n".utf8))
        }
    }

    /// Completes a control-channel `quit` right after `"ok\n"` has been written and the client
    /// socket closed, avoiding any fixed timer race.
    private func finishControlQuitIfPending() {
        guard pendingControlQuit else { return }
        pendingControlQuit = false
        finishAutomatedQuit()
    }

    private func finishAutomatedQuit() {
        isAutomatedQuit = true
        state?.cancelFinalRender()
        state?.stopFinalRender()
        state?.stopVideoRender()
        state?.autosaveTask?.cancel()
        state?.removeBackup()
        state?.cleanupEphemeralDefaults()
        controlChannel?.close()
        controlChannel = nil
        if let modal = NSApp.modalWindow {
            // Schedule termination for after the modal loop unwinds, then stop the modal cleanly
            // without `abortModal()` (which throws an ObjC exception across Swift frames).
            DispatchQueue.main.async { NSApp.terminate(nil) }
            if let panel = modal as? NSSavePanel {
                panel.cancel(nil)
            } else {
                NSApp.stopModal(withCode: .abort)
            }
        } else {
            NSApp.terminate(nil)
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if isAutomatedQuit { return .terminateNow }
        guard let state else { return .terminateNow }
        // A number box still being typed in sends its value only when it loses focus, during
        // SwiftUI's next update: end the typing, then quit again on the next turn, so the
        // question below sees the typed value.
        // (Only if the box let go, or this would go round forever.)
        if FileMenu.endsTypingUnderWay() {
            DispatchQueue.main.async { NSApp.terminate(nil) }
            return .terminateCancel
        }
        // That kept render being saved again from the strip: it counts as unsaved until its
        // file is written, so the question below would say it "couldn't be written" and Quit
        // Without Saving could end mid-write. Wait for the file, then quit again for the other
        // questions; if the retry failed too, stay open with the strip.
        if let retriedSave = state.retriedSaveOutcome {
            Task { if await retriedSave.value { NSApp.terminate(nil) } }
            return .terminateCancel
        }
        // A finished render whose file couldn't be written, kept so the strip can save it another way.
        if !state.confirmLosingUnsavedFinalRender(by: .quitting) { return .terminateCancel }

        var savesFinalRender = false
        if state.finalRender != nil {
            switch askAboutFinalRender() {
            case .alertSecondButtonReturn: savesFinalRender = true
            case .alertThirdButtonReturn: break
            default: return .terminateCancel  // Keep Rendering
            }
        }
        var finishesVideoFrame = false
        if let video = state.videoRender {
            // The buttons depend on this; the render may move on while the alert is up.
            let makingMovie = video.isMakingMovie
            switch askAboutVideoRender(video, makingMovie: makingMovie) {
            case .alertSecondButtonReturn where !makingMovie: finishesVideoFrame = true
            case .alertSecondButtonReturn: break  // Quit Now while making the movie: every frame is on disk
            case .alertThirdButtonReturn: break  // finished frames are already on disk
            default: return .terminateCancel  // Keep Rendering
            }
        }
        switch state.askAboutUnsavedChanges() {
        case .cancel: return .terminateCancel
        case .save: if !state.save() { return .terminateCancel }  // save panel cancelled, or it failed
        case .discard, nil: break
        }

        if finishesVideoFrame {
            // The frame under way is written, then quit. macOS waits for the reply.
            state.stopVideoRender()
            Task {
                await state.videoRenderTask?.value
                sender.reply(toApplicationShouldTerminate: true)
            }
            return .terminateLater
        }
        guard savesFinalRender else { return .terminateNow }
        // Stop & Save, then quit once it's written. macOS waits for the reply (terminateLater).
        // If the save failed, stay open: the strip offers to save it another way.
        state.stopFinalRender()
        Task {
            await state.finalRenderTask?.value
            sender.reply(toApplicationShouldTerminate: state.unsavedFinalRender == nil)
        }
        return .terminateLater
    }

    private func askAboutVideoRender(_ video: VideoRender, makingMovie: Bool) -> NSApplication.ModalResponse {
        let alert = NSAlert()
        if makingMovie {
            alert.messageText = "A movie is being made"
            alert.informativeText = "All \(video.frames.count) frames are saved in “\(video.folder.url.lastPathComponent)”. Render the same movie again later and it goes straight to making the movie."
            alert.addButton(withTitle: "Keep Making Movie")   // the default: Return keeps it
            alert.addButton(withTitle: "Quit Now")
            return ControlAlert.run(alert)
        }
        alert.messageText = "A video is rendering"
        alert.informativeText = "\(video.framesFinished) of \(video.frames.count) frames are done and saved in “\(video.folder.url.lastPathComponent)”. Render Video into the same folder later to resume."
        alert.addButton(withTitle: "Keep Rendering")          // the default: Return keeps it
        alert.addButton(withTitle: "Finish This Frame and Quit")
        alert.addButton(withTitle: "Quit Now")
        return ControlAlert.run(alert)
    }

    private func askAboutFinalRender() -> NSApplication.ModalResponse {
        let alert = NSAlert()
        alert.messageText = "A final render is running"
        alert.informativeText = "Quitting now loses it. You can save the samples done so far, then quit."
        alert.addButton(withTitle: "Keep Rendering")          // the default: Return keeps it
        alert.addButton(withTitle: "Save What’s Done and Quit")
        alert.addButton(withTitle: "Quit Without Saving")
        alert.buttons[2].hasDestructiveAction = true
        return ControlAlert.run(alert)
    }
}
