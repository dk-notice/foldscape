import SwiftUI

/// The app's entry point: one window showing the viewport.
@main
struct FoldscapeApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    // A single window, so one state is enough. Files are opened into it (File menu, Finder).
    @State private var state = AppState.forLaunch()
    /// Set once the window has appeared; closing it quits, so it never goes back.
    @State private var windowIsOpen = false

    var body: some Scene {
        WindowGroup("Foldscape") {
            ContentView(state: state)
                .onAppear {
                    appDelegate.state = state
                    windowIsOpen = true
                }
        }
        .defaultSize(width: 1440, height: 930)
        // Files opened from Finder go to `AppDelegate.application(_:open:)`. While the window is
        // open SwiftUI must leave them alone: it would make a new window (and renderer) for each.
        // (A `Window` scene instead closes and reopens its window, and closing quits.) But an app
        // launched by opening a file gets its first window only from a scene that takes the file.
        .handlesExternalEvents(matching: windowIsOpen ? [] : ["*"])
        .commands {
            // Open/Save (and no New Window: every window would share the one scene above).
            FileMenu(state: state)
            CommandGroup(after: .undoRedo) {
                let showsHistory = state.workspace.showsUndoHistory
                Button(showsHistory ? "Hide Undo History" : "Show Undo History") {
                    state.workspace.showsUndoHistory.toggle()
                }
                .keyboardShortcut("z", modifiers: [.command, .option])
            }
            PresetsMenu(state: state)
            // Visual hunting tools (Studio Drawer, Variations, Pins, Scoped Mutate).
            CommandMenu("Studio") {
                let showsBrowser = state.workspace.showsStudioBrowser
                Button(showsBrowser ? "Hide Studio Drawer" : "Show Studio Drawer") {
                    state.workspace.showsStudioBrowser.toggle()
                }
                .keyboardShortcut("b", modifiers: [.command, .option])
                Button("Variations Grid") { FileMenu.afterEditing { state.openVariations() } }
                    .keyboardShortcut("v", modifiers: [.command, .option])
                Button("Pin Snapshot") { FileMenu.afterEditing { state.pinSnapshot() } }
                    .keyboardShortcut("b")
                let showsPins = state.workspace.showsPinsStrip
                Button(showsPins ? "Hide Pins Strip" : "Show Pins Strip") {
                    state.workspace.showsPinsStrip.toggle()
                }
                .keyboardShortcut("p", modifiers: [.command, .option])
                Divider()
                ForEach(Mutation.Scope.allCases, id: \.self) { scope in
                    Button("Mutate \(scope.name)") { FileMenu.afterEditing { state.mutate(scope) } }
                }
            }
            // Keep Mix, Swap, and Shuffle B, also on the strip under the picture. Read here so the
            // menu rebuilds when they become possible (as with debugView below).
            CommandMenu("Mixer") {
                // Not between keys or while playing: the picture is the timeline's then.
                let canKeep = state.canKeepMix, canSwap = state.canSwapMixerEnds, canShuffle = state.canShuffleMixerB
                Button("Keep Mix") { FileMenu.afterEditing { state.keepMix() } }
                    .keyboardShortcut("k")
                    .disabled(!canKeep)
                Button("Swap A and B") { FileMenu.afterEditing { state.swapMixerEnds() } }
                    .keyboardShortcut("k", modifiers: [.command, .shift])
                    .disabled(!canSwap)
                Divider()
                Button("Shuffle B") { FileMenu.afterEditing { state.shuffleMixerB() } }
                    .keyboardShortcut("b", modifiers: [.command, .shift])
                    .disabled(!canShuffle)
            }
            // Also on the strip. Space plays too (AppDelegate), except while typing in a box.
            CommandMenu("Timeline") {
                let playing = state.isPlaying, canPlay = state.canPlay
                let canAdd = state.canAddKey, canDelete = state.canDeleteKey, hasKeys = !state.timeline.isEmpty
                let canDuplicate = state.canDuplicateKey, canCloseLoop = state.canCloseLoop, canStretch = state.canStretchKeys
                let canSmoothTangents = state.canSmoothTangents, canInitCurveKeys = state.canInitCurveKeys
                Button(playing ? "Pause" : "Play") { FileMenu.afterEditing { state.togglePlayback() } }
                    .keyboardShortcut(.space, modifiers: .option)
                    .disabled(!canPlay)
                let loops = state.loops
                Toggle("Loop", isOn: Binding(get: { loops }, set: { state.setLoops($0) }))
                let smooth = state.timeline.cameraPath == .smooth
                Toggle("Smooth Camera Path", isOn: Binding(get: { smooth },
                                                           set: { on in FileMenu.afterEditing { state.setCameraPath(on ? .smooth : .straight) } }))
                let autoKey = state.autoKey
                Toggle("Auto-Key", isOn: Binding(get: { autoKey }, set: { state.autoKey = $0 }))
                let customCamera = state.usesCustomCamera
                Toggle("Custom Camera Preview", isOn: Binding(get: { customCamera },
                                                              set: { on in FileMenu.afterEditing { state.setCustomCamera(on) } }))
                let showEmpty = state.timelineView.showsEmptyLanes
                Toggle("Show Empty Lanes", isOn: Binding(get: { showEmpty }, set: { state.timelineView.showsEmptyLanes = $0 }))
                let showCurves = state.timelineView.showsCurveEditor
                Toggle("Show Curve Editor", isOn: Binding(get: { showCurves }, set: { state.timelineView.showsCurveEditor = $0 }))
                Divider()
                Menu("Quick Loops") {
                    ForEach(Timeline.QuickLoop.allCases) { loop in
                        let enabled = state.canApplyQuickLoop(loop)
                        Button(loop.title) { FileMenu.afterEditing { state.applyQuickLoop(loop) } }
                            .disabled(!enabled)
                    }
                }
                Button("Close Loop") { FileMenu.afterEditing { state.closeLoop() } }
                    .disabled(!canCloseLoop)
                Button("Stretch Keys to Length") { FileMenu.afterEditing { state.stretchKeysToLength() } }
                    .disabled(!canStretch)
                Button("Smooth Tangents") { FileMenu.afterEditing { state.smoothTangents() } }
                    .disabled(!canSmoothTangents)
                Button("Init Keys [0,1]") { FileMenu.afterEditing { state.initCurveKeys() } }
                    .disabled(!canInitCurveKeys)
                Divider()
                Button("Add Key") { FileMenu.afterEditing { state.addKey() } }
                    .keyboardShortcut("k", modifiers: [.command, .option])
                    .disabled(!canAdd)
                Button("Duplicate Key") { FileMenu.afterEditing { state.duplicateSelectedKey() } }
                    .disabled(!canDuplicate)
                Button("Delete Key") {
                    FileMenu.afterEditing { state.deleteSelectedKey() }
                }
                .keyboardShortcut(.delete, modifiers: [.command, .option])
                .disabled(!canDelete)
                Divider()
                Button("Previous Key") { FileMenu.afterEditing { state.goToPreviousKey() } }
                    .keyboardShortcut("[")
                    .disabled(!hasKeys || playing)
                Button("Next Key") { FileMenu.afterEditing { state.goToNextKey() } }
                    .keyboardShortcut("]")
                    .disabled(!hasKeys || playing)
                Button("Go to Start") { FileMenu.afterEditing { state.goToStart() } }
                    .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
                    .disabled(playing)
                Button("Go to End") { FileMenu.afterEditing { state.goToEnd() } }
                    .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
                    .disabled(playing)
            }
            // Sits in the View menu. ⌘0 is the usual "back to the default view" shortcut.
            CommandGroup(before: .toolbar) {
                Button("Reset Camera") { FileMenu.afterEditing { state.resetCamera() } }
                    .keyboardShortcut("0", modifiers: .command)
                // Step 22b. ⌘9 beside ⌘0 (the debug views take ⌘1 onwards, and stop well short of 9).
                Button("Frame Shape") { FileMenu.afterEditing { state.frameShape() } }
                    .keyboardShortcut("9", modifiers: .command)
                Button("Get Out") { FileMenu.afterEditing { state.getOut() } }
                    .keyboardShortcut("0", modifiers: [.command, .shift])
                let trackpadScrollZooms = state.viewport.trackpadScrollZooms
                let invertMouseScrollZoom = state.viewport.invertMouseScrollZoom
                let cameraSlots = state.cameraSlots
                Menu("Camera Slots") {
                    ForEach(0..<CameraSlots.count, id: \.self) { index in
                        Button("Recall Slot \(index + 1)") {
                            FileMenu.afterEditing { state.recallCameraSlot(index) }
                        }
                        .disabled(cameraSlots[index] == nil)
                    }
                    Divider()
                    ForEach(0..<CameraSlots.count, id: \.self) { index in
                        Button("Save Slot \(index + 1)") {
                            FileMenu.afterEditing { state.saveCameraSlot(index) }
                        }
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [.command, .control])
                    }
                    Divider()
                    Button("Clear All Slots") {
                        FileMenu.afterEditing { state.clearAllCameraSlots() }
                    }
                    .disabled(cameraSlots.isEmpty)
                }
                Menu("Navigation") {
                    Toggle("Trackpad Scroll Zooms", isOn: Binding(
                        get: { trackpadScrollZooms },
                        set: { state.viewport.trackpadScrollZooms = $0 }
                    ))
                    Toggle("Invert Mouse Scroll Zoom", isOn: Binding(
                        get: { invertMouseScrollZoom },
                        set: { state.viewport.invertMouseScrollZoom = $0 }
                    ))
                }
                Divider()
                // ⌘1 onwards, in menu order. Toggles show a checkmark on the current view.
                // Reading debugView here, in the body, makes the menu rebuild when it changes;
                // a read inside the Binding's closure alone isn't tracked.
                let current = state.viewport.debugView
                ForEach(Array(DebugView.allCases.enumerated()), id: \.offset) { index, view in
                    Toggle(view.name, isOn: Binding(
                        get: { current == view },
                        set: { if $0 { state.viewport.debugView = view } }
                    ))
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
                }
                Divider()
                // Read here for the same reason as debugView above.
                let denoise = state.viewport.denoise
                Toggle("Denoise", isOn: Binding(get: { denoise }, set: { state.viewport.denoise = $0 }))
                    .keyboardShortcut("d", modifiers: .command)
                Divider()
                // Independent panel toggles matching the toolbar's Studio, Mix, Edit, and Animate pills.
                let showsInspector = state.workspace.showsInspector
                Button(showsInspector ? "Hide Inspector" : "Show Inspector") { state.workspace.showsInspector.toggle() }
                    .keyboardShortcut("i", modifiers: [.command, .control])
                Button(state.workspace.showsMixer ? "Hide Mixer" : "Show Mixer") { state.workspace.showsMixer.toggle() }
                    .keyboardShortcut("m", modifiers: [.command, .option])
                Button(state.workspace.showsTimeline ? "Hide Timeline" : "Show Timeline") { state.workspace.showsTimeline.toggle() }
                    .keyboardShortcut("t", modifiers: [.command, .control])
                let isCleanCanvas = state.workspace.isCleanCanvas
                Button(isCleanCanvas ? "Exit Clean Canvas" : "Clean Canvas") {
                    FileMenu.afterEditing { state.workspace.toggleCleanCanvas() }
                }
                Divider()
                // ⌥⌘1–4 like Xcode's inspector tabs; they open the inspector if it's hidden.
                let tab = state.workspace.inspectorTab
                ForEach(Array(InspectorTab.allCases.enumerated()), id: \.offset) { index, choice in
                    Toggle(choice.name, isOn: Binding(
                        get: { tab == choice },
                        set: { _ in
                            state.workspace.inspectorTab = choice
                            state.workspace.showsInspector = true
                        }
                    ))
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [.command, .option])
                }
                // Step 40b: also the switch at the right of the inspector's tabs.
                let onlyAnimated = state.filtersInspector
                Toggle("Show Only Animated Settings", isOn: Binding(get: { onlyAnimated },
                                                                    set: { on in FileMenu.afterEditing { state.workspace.showsOnlyAnimated = on } }))
                    .disabled(!state.timeline.animatesAnything)
                Divider()
                let followSystem = state.workspace.windowAppearance == .system
                Toggle("Follow System Appearance", isOn: Binding(
                    get: { followSystem },
                    set: { state.workspace.windowAppearance = $0 ? .system : .darkroom }
                ))
                Divider()
            }
            CommandGroup(replacing: .help) {
                Button("Shortcuts & Gestures") { state.workspace.showsShortcuts.toggle() }
                    .keyboardShortcut("/")
            }
        }
    }
}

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
            && !OrbitBenchmark.isRequested(in: environment)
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
