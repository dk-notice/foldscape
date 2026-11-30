import SwiftUI

/// The app's entry point: one window showing the viewport.
@main
struct FoldscapeApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    // A single window, so one state is enough. Files are opened into it (File menu).
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup("Foldscape") {
            ContentView(state: state)
                .onAppear { appDelegate.state = state }
        }
        .defaultSize(width: 1440, height: 930)
        .commands {
            // Open/Save (and no New Window: every window would share the one scene above).
            FileMenu(state: state)
            PresetsMenu(state: state)
            // Keep Mix and Swap, also on the strip under the picture. Read here so the menu
            // rebuilds when they become possible (as with debugView below).
            CommandMenu("Mixer") {
                let canKeep = state.mixer.isMixing, hasB = state.mixer.b != nil
                Button("Keep Mix") { FileMenu.afterEditing { state.keepMix() } }
                    .keyboardShortcut("k")
                    .disabled(!canKeep)
                Button("Swap A and B") { FileMenu.afterEditing { state.swapMixerEnds() } }
                    .keyboardShortcut("k", modifiers: [.command, .shift])
                    .disabled(!hasB)
            }
            // Sits in the View menu. ⌘0 is the usual "back to the default view" shortcut.
            CommandGroup(before: .toolbar) {
                Button("Reset Camera") { state.resetCamera() }
                    .keyboardShortcut("0", modifiers: .command)
                Divider()
                // ⌘1…⌘5, in menu order. Toggles show a checkmark on the current view.
                // Reading debugView here, in the body, makes the menu rebuild when it changes;
                // a read inside the Binding's closure alone isn't tracked.
                let current = state.debugView
                ForEach(Array(DebugView.allCases.enumerated()), id: \.offset) { index, view in
                    Toggle(view.name, isOn: Binding(
                        get: { current == view },
                        set: { if $0 { state.debugView = view } }
                    ))
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
                }
                Divider()
                // Read here for the same reason as debugView above.
                let denoise = state.denoise
                Toggle("Denoise", isOn: Binding(get: { denoise }, set: { state.denoise = $0 }))
                    .keyboardShortcut("d", modifiers: .command)
                Divider()
                // ⌥⌘1–3 like Xcode's inspector tabs; they open the inspector if it's hidden.
                let tab = state.inspectorTab
                ForEach(Array(InspectorTab.allCases.enumerated()), id: \.offset) { index, choice in
                    Toggle(choice.name, isOn: Binding(
                        get: { tab == choice },
                        set: { _ in
                            state.inspectorTab = choice
                            state.showsInspector = true
                        }
                    ))
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [.command, .option])
                }
                Divider()
                Button(state.showsMixer ? "Hide Mixer" : "Show Mixer") { state.showsMixer.toggle() }
                    .keyboardShortcut("m", modifiers: [.command, .option])
                Divider()
            }
            // View → Show/Hide Inspector (⌃⌘I), the system's standard command for .inspector.
            InspectorCommands()
        }
    }
}

/// macOS apps normally keep running after their last window closes. Foldscape has a single
/// window, so closing it means "I'm done": quit instead of lingering in the Dock.
/// Quitting while a final render runs asks first: a render can take hours.
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The app's state, handed over when the window appears, for the quit question.
    var state: AppState?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// One window, so no window tabs (and no Show Tab Bar in the View menu).
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let state, state.finalRender != nil else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "A final render is running"
        alert.informativeText = "Quitting now loses it. You can save the samples done so far, then quit."
        alert.addButton(withTitle: "Keep Rendering")          // the default: Return keeps it
        alert.addButton(withTitle: "Save What’s Done and Quit")
        alert.addButton(withTitle: "Quit Without Saving")
        alert.buttons[2].hasDestructiveAction = true
        switch alert.runModal() {
        case .alertSecondButtonReturn:
            // Stop & Save, then quit once it's written. macOS waits for the reply (terminateLater).
            // If the save failed, stay open: the strip offers to save it another way.
            state.stopFinalRender()
            Task {
                await state.finalRenderTask?.value
                sender.reply(toApplicationShouldTerminate: state.unsavedFinalRender == nil)
            }
            return .terminateLater
        case .alertThirdButtonReturn:
            return .terminateNow
        default:
            return .terminateCancel
        }
    }
}
