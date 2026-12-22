import Foundation

extension AppState {
    /// Shows or hides the fog (step 25a) as one undo step. A fog kept half thinned by Keep Mix comes
    /// back whole when shown again.
    func setFogShown(_ shown: Bool) {
        change(\.lighting.fog, actionName: shown ? "Show Fog" : "Hide Fog") {
            $0.isShown = shown
            if shown { $0.amount = 1 }
        }
    }
}
