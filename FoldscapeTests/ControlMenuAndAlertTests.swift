import AppKit
import Foundation
import Testing
@testable import Foldscape

/// Tests for `ControlMenuBar`: listing menus with enabled/checked state, invoking by path,
/// ellipsis fallback, and refusing disabled items or submenu headers.
@Suite(.tags(.model))
@MainActor
struct ControlMenuBarTests {
    private final class Target: NSObject {
        var calls: [String] = []
        @objc func handle(_ sender: NSMenuItem) {
            calls.append(sender.title)
        }
    }

    private static func makeMenu(target: Target) -> NSMenu {
        let bar = NSMenu(title: "Main")

        let viewRoot = NSMenuItem(title: "View", action: nil, keyEquivalent: "")
        let viewMenu = NSMenu(title: "View")
        viewMenu.autoenablesItems = false
        let clean = NSMenuItem(title: "Clean Canvas", action: #selector(Target.handle(_:)), keyEquivalent: "")
        clean.target = target
        let denoise = NSMenuItem(title: "Denoise", action: #selector(Target.handle(_:)), keyEquivalent: "")
        denoise.target = target
        denoise.state = .on
        let disabled = NSMenuItem(title: "Disabled Action", action: #selector(Target.handle(_:)), keyEquivalent: "")
        disabled.target = target
        disabled.isEnabled = false
        let hidden = NSMenuItem(title: "Secret", action: #selector(Target.handle(_:)), keyEquivalent: "")
        hidden.target = target
        hidden.isHidden = true

        let navItem = NSMenuItem(title: "Navigation", action: nil, keyEquivalent: "")
        let navMenu = NSMenu(title: "Navigation")
        navMenu.autoenablesItems = false
        let invert = NSMenuItem(title: "Invert Mouse Scroll Zoom", action: #selector(Target.handle(_:)), keyEquivalent: "")
        invert.target = target
        navMenu.addItem(invert)
        navItem.submenu = navMenu

        viewMenu.addItem(clean)
        viewMenu.addItem(NSMenuItem.separator())
        viewMenu.addItem(denoise)
        viewMenu.addItem(disabled)
        viewMenu.addItem(hidden)
        viewMenu.addItem(navItem)
        viewRoot.submenu = viewMenu
        bar.addItem(viewRoot)

        let presetsRoot = NSMenuItem(title: "Presets", action: nil, keyEquivalent: "")
        let presetsMenu = NSMenu(title: "Presets")
        presetsMenu.autoenablesItems = false
        let savePreset = NSMenuItem(title: "Save as Preset…", action: #selector(Target.handle(_:)), keyEquivalent: "")
        savePreset.target = target
        presetsMenu.addItem(savePreset)
        presetsRoot.submenu = presetsMenu
        bar.addItem(presetsRoot)
        return bar
    }

    @Test func listsAndInvokesMenuItemsAndRefusesDisabledAndSubmenus() throws {
        let target = Target()
        let bar = Self.makeMenu(target: target)

        let viewListing = try ControlMenuBar.list(in: bar, filter: "View")
        #expect(viewListing.contains("View > Clean Canvas\tenabled"))
        #expect(viewListing.contains("View > Denoise\tenabled\tchecked"))
        #expect(viewListing.contains("View > Disabled Action\tdisabled"))
        #expect(viewListing.contains("View > Navigation > Invert Mouse Scroll Zoom\tenabled"))
        #expect(!viewListing.contains("Secret"), "hidden items stay out of menus")

        // Case-insensitive match, submenu traversal, and ASCII `...` matching Unicode `…`.
        #expect(try ControlMenuBar.invoke(path: "view > navigation > invert mouse scroll zoom", in: bar)
                == "View > Navigation > Invert Mouse Scroll Zoom")
        #expect(try ControlMenuBar.invoke(path: "Presets > Save as Preset...", in: bar)
                == "Presets > Save as Preset…")
        #expect(target.calls == ["Invert Mouse Scroll Zoom", "Save as Preset…"])

        // Disabled items, submenus, and missing items are refused without firing anything.
        #expect(throws: ControlError("'View > Disabled Action' is disabled")) {
            try ControlMenuBar.invoke(path: "View > Disabled Action", in: bar)
        }
        #expect(throws: ControlError("'View > Navigation' is a submenu: choose one of 'Invert Mouse Scroll Zoom'")) {
            try ControlMenuBar.invoke(path: "View > Navigation", in: bar)
        }
        #expect(throws: ControlError.self) {
            try ControlMenuBar.invoke(path: "View > Missing", in: bar)
        }
        #expect(target.calls.count == 2)
    }
}

/// Step 65c-2's commands for alerts, dialogs and notices, where no alert is really run: what
/// the parser makes of them, that every alert in the app goes through `ControlAlert`, the
/// notices, and a sheet's dialog. Apart from `ControlAlertAndNoticeTests` since 2027-01-01, so
/// these four needn't wait their turn behind its real alerts.
@Suite(.tags(.model))
@MainActor
struct ControlDialogAndNoticeTests {
    @Test func parsesMenuAlertAnswerAndNoticeCommands() {
        #expect(ControlCommand.parse("menus") == .success(.menus(filter: nil)))
        #expect(ControlCommand.parse("menus View > Camera Slots") == .success(.menus(filter: "View > Camera Slots")))
        #expect(ControlCommand.parse("menu View > Clean Canvas") == .success(.menu(path: "View > Clean Canvas")))
        #expect(ControlCommand.parse("alert") == .success(.alert))
        #expect(ControlCommand.parse("answer Cancel") == .success(.answer(button: "Cancel", text: nil)))
        #expect(ControlCommand.parse("answer Save = Pin 1") == .success(.answer(button: "Save", text: "Pin 1")))
        #expect(ControlCommand.parse("notice") == .success(.notice(clear: false)))
        #expect(ControlCommand.parse("notice clear") == .success(.notice(clear: true)))
        #expect(ControlCommand.parse("window-id alert") == .success(.windowID(.alert)))

        for bad in ["menu View", "menu", "answer", "answer Save =", "answer = Pin 1", "notice extra", "window-id other"] {
            guard case .failure = ControlCommand.parse(bad) else {
                Issue.record("'\(bad)' should be refused")
                continue
            }
        }
    }

    /// Every `NSAlert` in Foldscape must go through `ControlAlert.run(_:)` so the control channel
    /// can read and answer it instead of deadlocking. (`NSOpenPanel` / `NSSavePanel` still call
    /// `panel.runModal()` directly.)
    @Test func everyNSAlertRunsThroughControlAlert() throws {
        let enumerator = try #require(FileManager.default.enumerator(at: InspectorCheckboxTests.appFolder,
                                                                     includingPropertiesForKeys: nil))
        let runModalCall = try Regex(#"\.runModal\s*\("#)
        let allowedPanelCall = try Regex(#"\bpanel\.runModal\s*\("#)
        var checked = 0
        for case let file as URL in enumerator where file.pathExtension == "swift" {
            if file.lastPathComponent == "ControlAlert.swift" { continue }
            checked += 1
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
            for (index, line) in lines.enumerated() {
                if line.trimmingCharacters(in: .whitespaces).hasPrefix("//") { continue }
                if line.contains(runModalCall) {
                    #expect(line.contains(allowedPanelCall),
                            "\(file.lastPathComponent):\(index + 1) calls .runModal() directly; route NSAlerts through ControlAlert.run(_:)")
                }
            }
        }
        #expect(checked > 30, "scanned Foldscape source files")
    }

    @Test func noticeReadsShowingLastAndClear() async {
        let state = AppState.forTests()
        #expect(await state.respondToControl("notice") == "none")

        state.viewport.showNotice("Camera Slot 1 is empty", duration: .seconds(10))
        #expect(await state.respondToControl("notice") == "showing: Camera Slot 1 is empty")

        state.viewport.clearNotice()
        #expect(await state.respondToControl("notice") == "last: Camera Slot 1 is empty")

        #expect(await state.respondToControl("notice clear") == "ok notice clear")
        #expect(await state.respondToControl("notice") == "none")
    }

    @Test func dialogReadbackAndAnswerWorksForSheetDialogs() async {
        let state = AppState.forTests()
        #expect(await state.respondToControl("alert") == "none")
        #expect(await state.respondToControl("answer Cancel") == "error: no alert or dialog is open")

        var cancelled = 0
        state.openDialog = ControlAlert.Dialog(
            title: "Render Final Image",
            lines: ["1920 × 1080 · 0.1 GB of memory"],
            buttons: [
                .init(title: "Cancel", isCancel: true) { cancelled += 1; state.openDialog = nil },
                .init(title: "Render…", isDefault: true, isEnabled: false) {},
            ]
        )

        let description = await state.respondToControl("alert")
        #expect(description.contains("kind=dialog"))
        #expect(description.contains("title: Render Final Image"))
        #expect(description.contains("1920 × 1080"))
        #expect(description.contains("Cancel (cancel) | Render… (default, disabled)"))

        #expect(await state.respondToControl("answer Render...") == "error: 'Render…' is disabled")
        #expect(await state.respondToControl("answer Cancel = extra") == "error: this dialog has no alert text field")
        #expect(await state.respondToControl("answer Cancel") == "ok answer Cancel")
        #expect(cancelled == 1)
        #expect(await state.respondToControl("alert") == "none")
    }

}

/// Step 65c-2's modal-safe control-channel dispatch, with real alerts: each test runs an
/// `NSAlert` in `runModal()`, which holds the main thread for the whole process, so they run one
/// at a time.
@Suite(.serialized, .tags(.model))
@MainActor
struct ControlAlertAndNoticeTests {
    /// Proves that while a real `NSAlert` is blocked in `runModal()` (pausing `DispatchQueue.main`
    /// and `@MainActor`), the control channel reads it back, refuses non-modal commands cleanly,
    /// fills its text field, and clicks a button to end the modal loop without deadlocking.
    @Test func modalAlertCanBeReadTextFilledAndAnsweredWithoutDeadlock() async {
        let state = AppState.forTests()
        state.tracksModalAlerts = true
        let alert = NSAlert()
        alert.messageText = "Save as Preset"
        alert.informativeText = "The preset appears in the Presets menu."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        field.stringValue = "My Preset"
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")

        #expect(ControlAlert.titlesMatch("Don't Save", "Don’t Save"))
        #expect(ControlAlert.titlesMatch("Save as Preset...", "Save as Preset…"))

        // Detached background task talks to `respondToControl` while the main thread sits inside
        // `NSAlert.runModal()` — the exact path `ControlChannel`'s background socket queue takes.
        let driver = Task.detached { () -> (alertReply: String, blockedReply: String, windowReply: String, answerReply: String) in
            // Always close the modal if the test times out or fails, so `scripts/test.sh` can never hang.
            defer {
                ControlAlert.scheduleOnMainRunLoop {
                    if ControlAlert.currentAlert != nil {
                        NSApp.stopModal(withCode: .abort)
                    }
                }
            }
            // Wait up to 5 s until the alert is actually active in the modal loop.
            for _ in 0..<250 {
                let open = await state.respondToControl("alert")
                if open.contains("title: Save as Preset") {
                    let blocked = await state.respondToControl("state")
                    let wid = await state.respondToControl("window-id alert")
                    let answered = await state.respondToControl("answer Save = Pin 1")
                    return (open, blocked, wid, answered)
                }
                try? await Task.sleep(for: .milliseconds(20))
            }
            return ("timeout", "", "", "")
        }

        let response = ControlAlert.run(alert)
        let result = await driver.value

        #expect(response == .alertFirstButtonReturn)
        #expect(field.stringValue == "Pin 1")
        #expect(result.alertReply.contains("kind=alert"))
        #expect(result.alertReply.contains("field: My Preset"))
        #expect(result.alertReply.contains("Save (default) | Cancel (cancel)"))
        #expect(result.blockedReply.hasPrefix("error: an alert is open (\"Save as Preset\")"))
        #expect(Int(result.windowReply) != nil)
        #expect(result.answerReply == "ok answer Save")
    }

    /// A menu item that opens an alert (the Palette Library's My Palettes > Save Current
    /// Gradient…, step 70d): `choose` replies at once and names the alert, as `press` does,
    /// instead of waiting for an answer that only another command can give.
    @Test func choosingAMenuItemThatOpensAnAlertRepliesAtOnce() async {
        let state = AppState.forTests()
        state.tracksModalAlerts = true
        let register = ControlRegister()
        state.controlRegister = register
        var response: NSApplication.ModalResponse?
        let option = ControlOption(title: "Save Current Gradient…") {
            // As `FileMenu.afterEditing` does: the action runs a turn of the main queue later.
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.messageText = "Save Palette"
                alert.addButton(withTitle: "Save")
                alert.addButton(withTitle: "Cancel")
                response = ControlAlert.run(alert)
            }
        }
        register.update(UUID(), .init(section: "Palette Library", name: "My Palettes",
                                      kind: .choice(options: [option], current: nil), isEnabled: true))

        let driver = Task.detached { () -> (chooseReply: String, answerReply: String) in
            // Always close the modal if the test fails, so `scripts/test.sh` can never hang.
            defer {
                ControlAlert.scheduleOnMainRunLoop {
                    if ControlAlert.currentAlert != nil {
                        NSApp.stopModal(withCode: .abort)
                    }
                }
            }
            // Three dots for the item's "…", as `menu` and `answer` take them (outside review, T2 #16).
            let chosen = await state.respondToControl("choose My Palettes = Save Current Gradient...")
            let answered = await state.respondToControl("answer Cancel")
            return (chosen, answered)
        }
        let result = await driver.value

        #expect(result.chooseReply == "ok choose Palette Library/My Palettes (alert: \"Save Palette\")")
        #expect(result.answerReply == "ok answer Cancel")
        #expect(response == .alertSecondButtonReturn)
    }

    /// A button, or a dialog's button, whose action opens an alert itself instead of a turn of
    /// the main queue later (`FileMenu.afterEditing`): `press` and `answer` still reply at once
    /// and name the alert. Run inside the command's own run-loop block, the action would hold
    /// the reply until the alert closed, which only another command can do (outside review,
    /// T2 #15). No button does this today; the rule is for the next one.
    @Test func aButtonThatOpensAnAlertItselfStillRepliesAtOnce() async {
        let state = AppState.forTests()
        state.tracksModalAlerts = true
        let register = ControlRegister()
        state.controlRegister = register
        var responses: [NSApplication.ModalResponse] = []
        let ask = {
            let alert = NSAlert()
            alert.messageText = "Replace File"
            alert.addButton(withTitle: "Replace")
            alert.addButton(withTitle: "Cancel")
            responses.append(ControlAlert.run(alert))
        }
        register.update(UUID(), .init(section: "Export", name: "Save",
                                      kind: .button(value: nil, press: ask), isEnabled: true))

        // A dialog stays open under the alert: an answer goes to the alert while one is up.
        // Its second button waits a turn of the main queue first, as the real dialogs' Render…
        // does (`FileMenu.afterEditing`): the reply must wait for that turn too.
        let dialog = ControlAlert.Dialog(title: "Render Video", lines: [], buttons: [
            .init(title: "Render", isDefault: true) { ask() },
            .init(title: "Render Later") { DispatchQueue.main.async { state.openDialog = nil; ask() } },
        ])
        state.openDialog = dialog

        // Without the fix the reply waits for the alert: this closes it after a while, so the
        // test fails on a reply that doesn't name the alert instead of hanging the run. It is
        // cancelled before it acts when the replies come at once.
        let rescue = Task.detached {
            try await Task.sleep(for: .seconds(5))
            ControlAlert.scheduleOnMainRunLoop {
                if ControlAlert.currentAlert != nil { NSApp.stopModal(withCode: .abort) }
            }
        }
        let driver = Task.detached { () -> [String] in
            var replies = [await state.respondToControl("press Export/Save")]
            replies.append(await state.respondToControl("answer Cancel"))
            for button in ["Render", "Render Later"] {
                replies.append(await state.respondToControl("answer \(button)"))
                replies.append(await state.respondToControl("answer Cancel"))
            }
            return replies
        }
        let replies = await driver.value
        rescue.cancel()

        #expect(replies == [
            "ok press Export/Save (alert: \"Replace File\")",
            "ok answer Cancel (dialog: \"Render Video\")",
            "ok answer Render (alert: \"Replace File\")",
            "ok answer Cancel (dialog: \"Render Video\")",
            "ok answer Render Later (alert: \"Replace File\")",
            "ok answer Cancel",
        ])
        #expect(responses == Array(repeating: .alertSecondButtonReturn, count: 3))
    }
}
