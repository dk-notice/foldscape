import AppKit
import Foundation
import Synchronization

/// Tracks open `NSAlert` modals and SwiftUI `.sheet` dialogs for the control channel (`alert`,
/// `answer`, `window-id alert`), and dispatches modal-safe work on the main run loop's common
/// modes so commands never deadlock while `NSAlert.runModal()` pauses `DispatchQueue.main`
/// (and therefore Swift's `@MainActor`).
enum ControlAlert {
    /// Snapshot of an open SwiftUI sheet dialog (`FinalRenderDialog`, `VideoRenderDialog`),
    /// populated only when launched with `--control`.
    struct Dialog {
        struct Button {
            let title: String
            var isDefault = false
            var isCancel = false
            var isEnabled = true
            let press: () -> Void
        }

        let title: String
        let lines: [String]
        let buttons: [Button]
    }

    /// Currently active `NSAlert`s run through `ControlAlert.run(_:)`, innermost last.
    private static var alertStack: [NSAlert] = []

    /// The top `NSAlert` currently running modally, if any.
    static var currentAlert: NSAlert? { alertStack.last }

    /// Runs `alert.runModal()` while tracking it for the control channel. Every `NSAlert` in
    /// Foldscape goes through here (`ControlAlertAndNoticeTests.everyNSAlertRunsThroughControlAlert`).
    @discardableResult
    static func run(_ alert: NSAlert) -> NSApplication.ModalResponse {
        alertStack.append(alert)
        defer {
            if let index = alertStack.lastIndex(where: { $0 === alert }) {
                alertStack.remove(at: index)
            }
        }
        return alert.runModal()
    }

    /// True while a tracked `NSAlert` or any AppKit modal window (`NSOpenPanel`, `NSSavePanel`)
    /// is running a modal session.
    static var isModalOpen: Bool {
        currentAlert != nil || NSApp.modalWindow != nil
    }

    /// Short title of the currently open modal alert or panel, if any.
    static var openModalTitle: String? {
        if let alert = currentAlert { return alert.messageText }
        if let panel = NSApp.modalWindow as? NSSavePanel {
            return panelTitle(panel)
        }
        if let modal = NSApp.modalWindow {
            return modal.title.isEmpty ? "Alert" : modal.title
        }
        return nil
    }

    /// Window number of an open `NSAlert` or modal panel, for `window-id alert`.
    static var modalWindowNumber: Int? {
        if let alert = currentAlert { return alert.window.windowNumber }
        return NSApp.modalWindow?.windowNumber
    }

    // MARK: Reading back alerts, dialogs and panels

    /// Describes the currently open alert, file panel, or sheet dialog, or `"none"`.
    static func describeOpen(in state: AppState) -> String {
        if state.tracksModalAlerts {
            if let alert = currentAlert {
                return formatAlert(alert)
            }
            if let panel = NSApp.modalWindow as? NSSavePanel {
                return formatPanel(panel)
            }
        }
        if let dialog = state.openDialog {
            return formatDialog(dialog)
        }
        if state.tracksModalAlerts, let modal = NSApp.modalWindow {
            let title = modal.title.isEmpty ? "Modal" : modal.title
            return "kind=alert\ntitle: \(title)"
        }
        return "none"
    }

    private static func formatAlert(_ alert: NSAlert) -> String {
        var lines = ["kind=alert", "title: \(alert.messageText)"]
        if !alert.informativeText.isEmpty {
            lines.append("message: \(singleLine(alert.informativeText))")
        }
        if let field = textField(in: alert) {
            lines.append("field: \(field.stringValue)")
        }
        let defaultCell = alert.window.defaultButtonCell
        let buttons = alert.buttons.map { button -> String in
            var tags: [String] = []
            if button.keyEquivalent == "\r" || (defaultCell != nil && button.cell === defaultCell) {
                tags.append("default")
            }
            if button.keyEquivalent == "\u{1b}" { tags.append("cancel") }
            if button.hasDestructiveAction { tags.append("destructive") }
            if !button.isEnabled { tags.append("disabled") }
            return tags.isEmpty ? button.title : "\(button.title) (\(tags.joined(separator: ", ")))"
        }
        if !buttons.isEmpty {
            lines.append("buttons: \(buttons.joined(separator: " | "))")
        }
        return lines.joined(separator: "\n")
    }

    private static func formatDialog(_ dialog: Dialog) -> String {
        var lines = ["kind=dialog", "title: \(dialog.title)"]
        let body = dialog.lines.map(singleLine).filter { !$0.isEmpty }
        if !body.isEmpty {
            lines.append("message: \(body.joined(separator: " | "))")
        }
        let buttons = dialog.buttons.map { button -> String in
            var tags: [String] = []
            if button.isDefault { tags.append("default") }
            if button.isCancel { tags.append("cancel") }
            if !button.isEnabled { tags.append("disabled") }
            return tags.isEmpty ? button.title : "\(button.title) (\(tags.joined(separator: ", ")))"
        }
        if !buttons.isEmpty {
            lines.append("buttons: \(buttons.joined(separator: " | "))")
        }
        return lines.joined(separator: "\n")
    }

    private static func formatPanel(_ panel: NSSavePanel) -> String {
        var lines = ["kind=panel", "title: \(panelTitle(panel))"]
        if let message = panel.message, !message.isEmpty {
            lines.append("message: \(singleLine(message))")
        }
        let prompt = panel.prompt ?? (panel is NSOpenPanel ? "Open" : "Save")
        lines.append("buttons: Cancel (cancel) | \(prompt) (default)")
        return lines.joined(separator: "\n")
    }

    private static func panelTitle(_ panel: NSSavePanel) -> String {
        if !panel.title.isEmpty { return panel.title }
        return panel is NSOpenPanel ? "Open" : "Save"
    }

    private static func singleLine(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func textField(in alert: NSAlert) -> NSTextField? {
        if let field = alert.accessoryView as? NSTextField { return field }
        return alert.accessoryView?.subviews.compactMap { $0 as? NSTextField }.first
    }

    // MARK: Answering an alert, dialog or panel

    /// Clicks the named button on the currently open alert, sheet dialog, or file panel (optionally
    /// setting an alert's text field first). Returns the canonical title of the button pressed.
    static func triggerAnswer(button buttonName: String, text: String?, in state: AppState) throws -> String {
        if state.tracksModalAlerts, let alert = currentAlert {
            guard let button = matchItem(named: buttonName, in: alert.buttons, title: \.title) else {
                let titles = alert.buttons.map { "'\($0.title)'" }.joined(separator: ", ")
                throw ControlError("alert has no button '\(buttonName)': it has \(titles)")
            }
            guard button.isEnabled else {
                throw ControlError("'\(button.title)' is disabled")
            }
            if let text {
                guard let field = textField(in: alert) else {
                    throw ControlError("this alert has no text field")
                }
                field.stringValue = text
                // If the field's editor is active, keep it in sync so nothing overwrites our value.
                if let editor = alert.window.fieldEditor(false, for: field) {
                    editor.string = text
                }
            }
            let title = button.title
            button.performClick(nil)
            return title
        }

        if state.tracksModalAlerts, let panel = NSApp.modalWindow as? NSSavePanel {
            if text != nil {
                throw ControlError("file panels don't accept text input over the control channel")
            }
            guard titlesMatch(buttonName, "Cancel") else {
                throw ControlError("file panels can only be cancelled over the control channel (use 'answer Cancel')")
            }
            panel.cancel(nil)
            return "Cancel"
        }

        if let dialog = state.openDialog {
            if text != nil {
                throw ControlError("this dialog has no alert text field")
            }
            guard let button = matchItem(named: buttonName, in: dialog.buttons, title: \.title) else {
                let titles = dialog.buttons.map { "'\($0.title)'" }.joined(separator: ", ")
                throw ControlError("dialog has no button '\(buttonName)': it has \(titles)")
            }
            guard button.isEnabled else {
                throw ControlError("'\(button.title)' is disabled")
            }
            let title = button.title
            // A turn of the main queue later, not inside the command's run-loop block, which a
            // button that opens an alert itself would hold until the alert closed (as `menu`
            // and `press` do). The alert's and the panel's buttons above only end a modal
            // session, and the main queue may be waiting behind that very session.
            DispatchQueue.main.async { button.press() }
            return title
        }

        throw ControlError("no alert or dialog is open")
    }

    /// Suffix describing any modal alert, panel, or sheet dialog that is open after an action.
    static func postActionSuffix(in state: AppState) -> String {
        if state.tracksModalAlerts {
            if let alert = currentAlert {
                return " (alert: \"\(alert.messageText)\")"
            }
            if let panel = NSApp.modalWindow as? NSSavePanel {
                return " (panel: \"\(panelTitle(panel))\")"
            }
        }
        if let dialog = state.openDialog {
            return " (dialog: \"\(dialog.title)\")"
        }
        return ""
    }

    /// Case-insensitive title match, falling back to `...` ↔ `…` and `’` ↔ `'` normalization so
    /// shell callers need not type Unicode punctuation (e.g. `Don't Save`, `Save as Preset...`).
    nonisolated static func matchItem<Item>(named wanted: String, in items: [Item], title: (Item) -> String) -> Item? {
        let lower = wanted.lowercased()
        if let exact = items.first(where: { title($0).lowercased() == lower }) {
            return exact
        }
        let normalized = normalizePunctuation(lower)
        return items.first { normalizePunctuation(title($0).lowercased()) == normalized }
    }

    nonisolated static func titlesMatch(_ a: String, _ b: String) -> Bool {
        let la = a.lowercased(), lb = b.lowercased()
        return la == lb || normalizePunctuation(la) == normalizePunctuation(lb)
    }

    private nonisolated static func normalizePunctuation(_ text: String) -> String {
        text.replacingOccurrences(of: "...", with: "…")
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "‘", with: "'")
    }

    // MARK: Modal-safe main run loop dispatch

    /// Schedules `work` on the main run loop in `.commonModes` so it executes even while a modal
    /// `NSAlert.runModal()` session has paused `DispatchQueue.main`.
    nonisolated static func scheduleOnMainRunLoop(_ work: @MainActor @escaping @Sendable () -> Void) {
        let runLoop = CFRunLoopGetMain()
        CFRunLoopPerformBlock(runLoop, CFRunLoopMode.commonModes.rawValue) {
            MainActor.assumeIsolated { work() }
        }
        CFRunLoopWakeUp(runLoop)
    }

    /// Runs `work` on the main thread via `.commonModes` and returns its result without needing
    /// `DispatchQueue.main` (which `NSAlert.runModal()` pauses).
    nonisolated static func performOnMainRunLoop<T: Sendable>(
        _ work: @MainActor @escaping @Sendable () throws -> T
    ) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            let runLoop = CFRunLoopGetMain()
            CFRunLoopPerformBlock(runLoop, CFRunLoopMode.commonModes.rawValue) {
                let result = Result { try MainActor.assumeIsolated { try work() } }
                continuation.resume(with: result)
            }
            CFRunLoopWakeUp(runLoop)
        }
    }

    /// Waits for one main-run-loop `.beforeWaiting` pass in `.commonModes`.
    nonisolated static func waitOneMainRunLoopPass() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let runLoop = CFRunLoopGetMain()
            let observer = CFRunLoopObserverCreateWithHandler(
                nil, CFRunLoopActivity.beforeWaiting.rawValue, false, CFIndex.max
            ) { _, _ in
                continuation.resume()
            }
            CFRunLoopAddObserver(runLoop, observer, .commonModes)
            CFRunLoopWakeUp(runLoop)
        }
    }

    /// Runs `action` on the main run loop and waits until either its deferred `DispatchQueue.main`
    /// work (an action queued a turn later, and one more turn such as `FileMenu.afterEditing`
    /// under it) finishes and SwiftUI settles, OR a new modal alert/panel
    /// opens — returning immediately in the modal case instead of deadlocking on `DispatchQueue.main`.
    nonisolated static func performAndWaitForUI<T: Sendable>(
        _ action: @MainActor @escaping @Sendable () throws -> T
    ) async throws -> T {
        let mainQueueDrained = Mutex(false)
        let (result, previousAlertID, previousModalID): (T, ObjectIdentifier?, ObjectIdentifier?) = try await performOnMainRunLoop {
            let prevAlert = ControlAlert.currentAlert.map(ObjectIdentifier.init)
            let prevModal = NSApp.modalWindow.map(ObjectIdentifier.init)
            let value = try action()
            // Two turns of the main queue, not one. `press`, `choose`, `menu` and a dialog's
            // `answer` queue their action a turn later, and most actions then wait a turn
            // themselves (`FileMenu.afterEditing`): that second block is queued while the
            // first runs, so a marker queued here alone would run before it, and the reply
            // could miss the alert it opens. Queued from the first turn, the marker follows it.
            DispatchQueue.main.async {
                DispatchQueue.main.async {
                    mainQueueDrained.withLock { $0 = true }
                }
            }
            return (value, prevAlert, prevModal)
        }

        // Wait for either a new modal to appear or the main-queue marker to run.
        for _ in 0..<20 {
            await waitOneMainRunLoopPass()
            let settled = try await performOnMainRunLoop { () -> Bool in
                if let current = ControlAlert.currentAlert, ObjectIdentifier(current) != previousAlertID {
                    return true
                }
                if let modal = NSApp.modalWindow, ObjectIdentifier(modal) != previousModalID {
                    return true
                }
                return mainQueueDrained.withLock { $0 }
            }
            if settled { break }
        }

        // When not modal, wait one more pass so SwiftUI finishes updating views (e.g. a sheet or
        // section appearing after a toggle).
        let modalNow = try await performOnMainRunLoop { ControlAlert.isModalOpen }
        if !modalNow {
            await waitOneMainRunLoopPass()
        }
        return result
    }
}
