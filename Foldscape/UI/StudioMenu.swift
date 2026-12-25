import SwiftUI

/// The Studio menu: the visual hunting tools (Studio Drawer, Variations, Pins, scoped Mutate).
///
/// A value a menu item shows (a title, a checkmark, greyed out) is read in the body, so the menu
/// rebuilds when it changes; a read inside a `Binding`'s closure alone isn't tracked.
struct StudioMenu: Commands {
    let state: AppState

    var body: some Commands {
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
    }
}
