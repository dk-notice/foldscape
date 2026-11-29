import Foundation
import UserNotifications

/// How the last final render ended, for the strip at the bottom of the window.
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
    var finalRenderPixelSize: SIMD2<Int> { finalRenderSettings.pixelSize(window: renderProgress.pixelSize) }

    func startFinalRender(to url: URL) {
        guard finalRender == nil, let makeFinalRender else { return }
        let settings = finalRenderSettings
        let render = makeFinalRender(scene, settings.pixelSize(window: renderProgress.pixelSize), settings.samples)
        finalRender = render
        finalRenderOutcome = nil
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
                try await render.run(shouldPause: { [renderProgress] in renderProgress.isPreview })
                isSavingFinalRender = true
                try await render.save(as: settings.format, to: url)
                finalRenderOutcome = .saved(url)
                Self.notify("Final render saved", url.lastPathComponent)
            } catch is CancellationError {
                // Cancelled by the user: nothing to report.
            } catch {
                finalRenderOutcome = .failed(error.localizedDescription)
                Self.notify("Final render failed", error.localizedDescription)
            }
        }
    }

    /// Finishes the sample under way, then saves what's done.
    func stopFinalRender() { finalRender?.stop() }

    /// Drops the render without saving.
    func cancelFinalRender() { finalRenderTask?.cancel() }

    private static func askToNotify() {
        Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
    }

    private static func notify(_ title: String, _ body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString,
                                                                     content: content, trigger: nil))
    }
}
