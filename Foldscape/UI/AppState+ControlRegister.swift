import AppKit
import Foundation

/// The control channel's `controls`, `press`, `set` and `choose`: listing and working the
/// inspector controls on screen through `ControlRegister` (step 65c-1).
extension AppState {
    func listControls() async throws -> String {
        let register = try await settledRegister()
        return register.listing
    }

    /// Presses a button, or flips a checkbox or switch. Uses modal-safe waiting so pressing a
    /// button that opens an `NSAlert` or file panel replies immediately instead of deadlocking.
    nonisolated func pressControlModalSafe(named name: String) async throws -> String {
        try await actModalSafe("press", on: name) { entry in
            switch entry.kind {
            case .button(_, let press): return press
            case .toggle(let isOn, let set): return { set(!isOn) }
            case .colour(_, _, let openEditor):
                guard let openEditor else {
                    throw ControlError("'\(entry.fullName)' is a color, not a button: use 'set'")
                }
                return openEditor
            case .number, .choice:
                throw ControlError("'\(entry.fullName)' is a \(entry.kind.word), not a button: use '\(entry.kind.word == "menu" ? "choose" : "set")'")
            }
        }
    }

    /// Picks a menu's item. Modal-safe like `press`: an item that opens an alert (the Palette
    /// Library's My Palettes: Save, Rename, Move to Trash) replies at once, naming the alert.
    nonisolated func chooseControlModalSafe(named name: String, item: String) async throws -> String {
        try await actModalSafe("choose", on: name) { entry in
            guard case .choice(let options, _) = entry.kind else {
                throw ControlError("'\(entry.fullName)' is a \(entry.kind.word), not a menu")
            }
            // As `menu` and `answer` match a title: `...` for `…`, a straight quote for a curly one.
            guard let option = ControlAlert.matchItem(named: item, in: options, title: \.title) else {
                let titles = options.map { "'\($0.title)'" }.joined(separator: ", ")
                throw ControlError("'\(entry.fullName)' has no item '\(item)': it has \(titles)")
            }
            return option.pick
        }
    }

    /// Finds the enabled control called `name`, runs the action `act` gives for it, and replies
    /// once the views have caught up or an alert, panel or dialog has opened (then named in the
    /// reply): `ok <verb> <name> = <value>`, or without a value for a control that has none or
    /// went away.
    ///
    /// `act` only checks and hands back what to run: the action itself runs a turn of the main
    /// queue later, as `menu`'s does, never inside this command's run-loop block. An action
    /// that opens an alert itself would otherwise hold the block, and the reply with it, until
    /// the alert closed (`ControlAlertAndNoticeTests.aButtonThatOpensAnAlertItselfStillRepliesAtOnce`).
    private nonisolated func actModalSafe(
        _ verb: String, on name: String,
        _ act: @MainActor @escaping @Sendable (ControlRegister.Entry) throws -> () -> Void
    ) async throws -> String {
        await finishEditingAndSettleRegister()
        let fullName = try await ControlAlert.performAndWaitForUI { () throws -> String in
            guard let register = self.controlRegister else {
                throw ControlError("no control register: launch with --control")
            }
            let entry = try register.find(name)
            guard entry.isEnabled else {
                throw ControlError("'\(entry.fullName)' is disabled")
            }
            let action = try act(entry)
            // `performAndWaitForUI`'s marker waits for it, and for one more turn under it.
            DispatchQueue.main.async { action() }
            return entry.fullName
        }
        let suffix = try await ControlAlert.performOnMainRunLoop { ControlAlert.postActionSuffix(in: self) }
        if !suffix.isEmpty {
            return "ok \(verb) \(fullName)\(suffix)"
        }
        // Nothing modal is open, so the main queue runs: wait until the views have caught up,
        // or a picker's new choice is read back as its old one on a busy Mac (a full test run).
        await Self.viewsUpdated()
        return try await ControlAlert.performOnMainRunLoop { self.reply(verb, readingBack: fullName) }
    }

    private func finishEditingAndSettleRegister() async {
        await FileMenu.finishEditing()
        if controlRegister != nil {
            await Self.viewsUpdated()
        }
    }

    func setControl(named name: String, to value: ControlCommand.ControlValue) async throws -> String {
        let entry = try await enabledControl(named: name)
        switch (entry.kind, value) {
        case (.toggle(let isOn, let set), .isOn(let wanted)):
            guard isOn != wanted else { return "ok set \(entry.fullName) = \(wanted ? "on" : "off") (no change)" }
            set(wanted)
        case (.number(_, let set), .number(let number)):
            set(number)
        case (.colour(_, let set, _), .colour(let colour)):
            set(colour)
        case (.toggle, _):
            throw ControlError("'\(entry.fullName)' is a toggle: set it on or off")
        case (.number, _):
            throw ControlError("'\(entry.fullName)' is a number: set it to one number")
        case (.colour, _):
            throw ControlError("'\(entry.fullName)' is a color: set it to three numbers (red green blue, linear light)")
        case (.button, _):
            throw ControlError("'\(entry.fullName)' is a button: use 'press'")
        case (.choice, _):
            throw ControlError("'\(entry.fullName)' is a menu: use 'choose'")
        }
        await Self.viewsUpdated()
        return reply("set", readingBack: entry.fullName)
    }

    // MARK: Pieces

    private func settledRegister() async throws -> ControlRegister {
        guard let controlRegister else {
            throw ControlError("no control register: launch with --control")
        }
        // An earlier command (`tab light`, `preset …`) may have changed what is on screen.
        await Self.viewsUpdated()
        return controlRegister
    }

    private func enabledControl(named name: String) async throws -> ControlRegister.Entry {
        let entry = try await settledRegister().find(name)
        guard entry.isEnabled else {
            throw ControlError("'\(entry.fullName)' is disabled")
        }
        return entry
    }

    /// `ok <verb> <name> = <value>`, the value read back now (the caller waits for the views to
    /// catch up first), so a clamped number shows as what it became. A control that went away
    /// (Remove Light after the last light) is reported without one.
    private func reply(_ verb: String, readingBack fullName: String) -> String {
        guard let now = try? controlRegister?.find(fullName) else {
            return "ok \(verb) \(fullName) (no longer showing)"
        }
        let value = ControlRegister.valueText(now.kind)
        return value == "-" ? "ok \(verb) \(now.fullName)" : "ok \(verb) \(now.fullName) = \(value)"
    }

    /// Returns once SwiftUI has rebuilt the views for everything queued so far. A control's
    /// action waits a turn of the main queue itself (`FileMenu.afterEditing`), and what it
    /// changes reaches the views at the end of a run-loop pass; some then settle in a second
    /// pass (a section opening after its switch), so this waits for two.
    static func viewsUpdated() async {
        for _ in 0..<2 {
            await withCheckedContinuation { continuation in
                DispatchQueue.main.async { continuation.resume() }
            }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                // After SwiftUI's and Core Animation's own before-waiting work (the last order).
                let observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue,
                                                                  false, CFIndex.max) { _, _ in
                    continuation.resume()
                }
                CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
                CFRunLoopWakeUp(CFRunLoopGetMain())
            }
        }
    }
}
