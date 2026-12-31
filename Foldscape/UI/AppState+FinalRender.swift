import AppKit
import Foundation
import UserNotifications

/// How the last final render ended, for the strip at the top of the viewport.
enum FinalRenderOutcome: Equatable {
    case saved(URL)
    case failed(String)
}

/// Running a final render: start, stop early, cancel, and what happens around it. The render
/// itself is `FinalRender` (renderer layer); this is the app's side:
/// - the scene is copied when the render starts, so editing afterwards doesn't touch it;
/// - it pauses while the window follows the mouse (preview), so moving around stays smooth;
/// - macOS is told the app is doing work the user asked for, so the Mac doesn't idle-sleep
///   and App Nap doesn't slow it down;
/// - the Dock icon shows progress, and a notification says when it's saved (macOS shows it
///   when Foldscape isn't the front app).
extension AppState {
    /// The size `settings` gives for the window as it is now.
    var finalRenderPixelSize: SIMD2<Int> { finalRenderSettings.pixelSize(window: viewport.renderProgress.pixelSize) }

    /// - `discardingUnsaved`: the user agreed to lose the last render, whose file couldn't be
    ///   written (`confirmLosingUnsavedFinalRender`). Without that, nothing starts while one is kept.
    func startFinalRender(to url: URL, discardingUnsaved: Bool = false) {
        guard unsavedFinalRender == nil || discardingUnsaved else { return }
        pause()  // the render waits while the window previews, and playing previews non-stop
        guard !isRendering, let makeFinalRender else { return }
        let settings = finalRenderSettings
        let render = makeFinalRender(shownScene, finalRenderPixelSize, settings.samples, 0, settings.adaptiveSampling)
        finalRender = render
        finalRenderOutcome = nil
        unsavedFinalRender = nil
        Self.askToNotify()
        finalRenderTask = Task {
            let activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .idleSystemSleepDisabled], reason: "Rendering a final image")
            defer {
                ProcessInfo.processInfo.endActivity(activity)
                DockProgress.show(nil)
                finalRender = nil
                isSavingFinalRender = false
                finalRenderTask = nil
            }
            do {
                try await render.run(shouldPause: windowFollowsTheMouse)
                // A Cancel during the last GPU job isn't seen by `run`, which asks only before
                // each job: without this the cancelled render was still written over the file.
                try Task.checkCancellation()
            } catch is CancellationError {
                return  // cancelled by the user: nothing to report
            } catch {
                finalRenderOutcome = .failed(error.localizedDescription)
                Self.notify("Final render failed", error.localizedDescription)
                return
            }
            await save(render, as: settings.format, to: url)
        }
    }

    /// What a final render or a video is given to ask whether to wait: true while the window
    /// follows the mouse (preview), so moving around stays smooth.
    var windowFollowsTheMouse: () -> Bool {
        { [renderProgress = viewport.renderProgress] in renderProgress.isFollowingTheMouse }
    }

    /// Writes a finished render. If that fails the render is kept (`unsavedFinalRender`), so
    /// the strip can offer to save it as a 16-bit PNG instead of losing hours of samples.
    func save(_ render: FinalRender, as format: FinalRenderSettings.Format, to url: URL) async {
        isSavingFinalRender = true
        defer { isSavingFinalRender = false }
        do {
            try await render.save(as: format, to: url)
            unsavedFinalRender = nil
            finalRenderOutcome = .saved(url)
            Self.notify("Final render saved", url.lastPathComponent)
        } catch {
            unsavedFinalRender = render
            finalRenderOutcome = .failed("couldn't save “\(url.lastPathComponent)”: \(error.localizedDescription)")
            Self.notify("Final render not saved", error.localizedDescription)
        }
    }

    /// What would lose a kept, unsaved final render.
    enum LosingFinalRender { case quitting, newRender }

    /// Asks before a finished render whose file couldn't be written is lost. True when it may go
    /// (or there is none).
    func confirmLosingUnsavedFinalRender(by reason: LosingFinalRender) -> Bool {
        guard unsavedFinalRender != nil else { return true }
        let (loses, goAhead) = switch reason {
        case .quitting: ("Quitting now", "Quit Without Saving")
        case .newRender: ("Starting a new render", "Render Without Saving")
        }
        let alert = NSAlert()
        alert.messageText = "The last final render isn’t saved"
        alert.informativeText = "Its file couldn’t be written. \(loses) loses it; Cancel, then save it from the strip at the top of the picture."
        alert.addButton(withTitle: "Cancel")                  // the default: Return keeps it
        alert.addButton(withTitle: goAhead)
        alert.buttons[1].hasDestructiveAction = true
        return ControlAlert.run(alert) == .alertSecondButtonReturn
    }

    /// The save box's suggestion: the scene file's name (or "Foldscape") with the date and time.
    var finalRenderName: String {
        RenderFileName.stem(fileURL?.deletingPathExtension().lastPathComponent ?? "Foldscape", at: .now)
    }

    /// After a failed save: asks where to put the kept render as a 16-bit PNG (the format with
    /// the fewest limits), and writes it.
    func saveUnsavedFinalRenderAsPNG() {
        guard !isSavingFinalRender, let render = unsavedFinalRender else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = finalRenderName + ".png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        retrySaveFinalRender(render, to: url)
    }

    /// Saves a previously unsaved render as 16-bit PNG, ignoring overlapping retry requests.
    /// Internal (not private) for tests.
    func retrySaveFinalRender(_ render: FinalRender, to url: URL) {
        guard !isSavingFinalRender else { return }
        isSavingFinalRender = true
        retrySaveTask = Task {
            defer { retrySaveTask = nil }
            await save(render, as: .png16, to: url)
        }
    }

    /// A save retried from the strip that is still writing, for Quit to wait on: true once the
    /// file is written, false when the retry failed too (the render is still kept, and the
    /// strip still offers to save it). Nil when no retry is under way.
    var retriedSaveOutcome: Task<Bool, Never>? {
        guard let retry = retrySaveTask else { return nil }
        return Task {
            await retry.value
            return unsavedFinalRender == nil
        }
    }

    /// Finishes the sample under way, then saves what's done.
    func stopFinalRender() { finalRender?.stop() }

    /// Drops the render without saving.
    func cancelFinalRender() { finalRenderTask?.cancel() }

    /// Runs one exact-size final PNG render to completion for the control channel (`render`),
    /// without dialogs, notifications, or leaving a post-render banner behind. Reuses
    /// `makeFinalRender` and freezes `shownScene` just like the Render Final Image dialog, while
    /// keeping `finalRender` / `isSavingFinalRender` populated so `isRendering` blocks overlapping
    /// renders, the viewport yields at 128 samples, and the strip's Cancel stops it cleanly.
    func renderFinalFromControl(
        to url: URL,
        width: Int,
        height: Int,
        samples: Int,
        adaptive: Bool
    ) async throws -> Int {
        guard !url.hasDirectoryPath else {
            throw ControlError("render path is a directory: \(url.path)")
        }
        guard url.pathExtension.lowercased() == "png" else {
            throw ControlError("render path must end with .png")
        }
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue {
            throw ControlError("render path is a directory: \(url.path)")
        }
        let parent = url.deletingLastPathComponent()
        var parentIsDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: parent.path, isDirectory: &parentIsDirectory),
              parentIsDirectory.boolValue else {
            throw ControlError("destination folder does not exist: \(parent.path)")
        }
        guard !isRendering else {
            throw ControlError("another render is already running")
        }
        guard unsavedFinalRender == nil else {
            throw ControlError("an unsaved final render is waiting in the strip")
        }
        guard let makeFinalRender else {
            throw ControlError("renderer is not ready")
        }

        pause()  // playback previews non-stop and would pause the render
        let frozenScene = shownScene
        let render = makeFinalRender(frozenScene, SIMD2(width, height), samples, 0, adaptive)
        finalRender = render

        var outcome: Result<Int, Error> = .failure(ControlError("render did not finish"))
        let task = Task {
            let activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .idleSystemSleepDisabled],
                reason: "Rendering a final image"
            )
            defer {
                ProcessInfo.processInfo.endActivity(activity)
                DockProgress.show(nil)
                finalRender = nil
                isSavingFinalRender = false
                finalRenderTask = nil
            }
            do {
                try await render.run(shouldPause: windowFollowsTheMouse)
                try Task.checkCancellation()
                isSavingFinalRender = true
                try await render.save(as: .png, to: url)
                outcome = .success(render.samplesDone)
            } catch is CancellationError {
                outcome = .failure(ControlError("render was cancelled"))
            } catch {
                outcome = .failure(ControlError(error.localizedDescription))
            }
        }
        finalRenderTask = task
        await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
        return try outcome.get()
    }

    static func askToNotify() {
        Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
    }

    static func notify(_ title: String, _ body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString,
                                                                     content: content, trigger: nil))
    }
}
