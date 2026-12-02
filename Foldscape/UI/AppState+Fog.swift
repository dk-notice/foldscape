import Foundation

extension AppState {
    /// Shows or hides the fog (step 25a) as one undo step. A fog kept half thinned by Keep Mix comes
    /// back whole when shown again.
    func setFogShown(_ shown: Bool) {
        var fog = scene.lighting.fog
        fog.isShown = shown
        if shown { fog.amount = 1 }
        set(\.lighting.fog, to: fog, actionName: shown ? "Show Fog" : "Hide Fog")
    }
}
