import SwiftUI

/// Distance fog (step 25a), in the Light tab between Sky and Ground: off by default. The fog takes
/// the sky's color in each direction, so it has no color of its own. Every change is one undo step.
extension Inspector {
    var fogSection: some View {
        InspectorSection(title: "Fog", isExpanded: $showsFog, reset: resetFog) {
            LabeledContent("") {
                Toggle("Show fog", isOn: Binding(
                    get: { state.scene.lighting.fog.isShown },
                    set: { shown in FileMenu.afterEditing { state.setFogShown(shown) } }))
                    .help("Far things fade into the sky, and an endless ground melts into it at the horizon")
            }
            if state.scene.lighting.fog.isShown {
                numberRow("Distance", \.lighting.fog.distance, range: Fog.distanceRange, slider: 1...200,
                          scale: .logarithmic, actionName: "Change Fog Distance")
                    .help("How far away things are half hidden")
                numberRow("Hug ground", \.lighting.fog.hug, range: Fog.hugRange, slider: 0...4,
                          actionName: "Change Fog Hug")
                    .help("0: even everywhere. Higher: thick at the ground's height (also while the ground is hidden), thinning above it")
            }
        }
    }

    /// Distance and hug back to their defaults; whether it shows stays.
    private func resetFog() {
        var fog = Fog()
        fog.isShown = state.scene.lighting.fog.isShown
        state.set(\.lighting.fog, to: fog, actionName: "Reset Fog")
    }
}
