import SwiftUI

/// The Mixer menu: Keep Mix, Swap and Shuffle B, also on the strip under the picture
/// (`MixerStrip`). Each is greyed out between keys and while playing: the picture is the
/// timeline's then.
///
/// A value a menu item shows (a title, a checkmark, greyed out) is read in the body, so the menu
/// rebuilds when it changes; a read inside a `Binding`'s closure alone isn't tracked.
struct MixerMenu: Commands {
    let state: AppState

    var body: some Commands {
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
    }
}
