import SwiftUI

/// The Studio menu: the visual hunting tools (Variations, Pin Snapshot, scoped Mutate). Showing
/// and hiding the Studio Drawer and the Pins strip is in the View menu, with the other panels.
///
/// A value a menu item shows (a title, a checkmark, greyed out) is read in the body, so the menu
/// rebuilds when it changes; a read inside a `Binding`'s closure alone isn't tracked.
struct StudioMenu: Commands {
    let state: AppState

    var body: some Commands {
        CommandMenu("Studio") {
            Button("Variations Grid") { FileMenu.afterEditing { state.openVariations() } }
                .keyboardShortcut("v", modifiers: [.command, .option])
            Button("Pin Snapshot") { FileMenu.afterEditing { state.pinSnapshot() } }
                .keyboardShortcut("b")
            Divider()
            ForEach(Mutation.Scope.allCases, id: \.self) { scope in
                Button("Mutate \(scope.name)") { FileMenu.afterEditing { state.mutate(scope) } }
            }
        }
    }
}
