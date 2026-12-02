import SwiftUI

/// The sky and the light's colors and bounces (step 23b moved the sun to the Lights section).
/// Part of the scene, so every change is undoable (through `AppState.set`).
extension Inspector {
    var skySection: some View {
        InspectorSection(title: "Sky", isExpanded: $showsSky, reset: resetSky) {
            LabeledContent("Colors") {
                HStack(spacing: 6) {
                    lightColoursButton("Warm", .warm)
                    lightColoursButton("Neutral", .neutral)
                    lightColoursButton("Cool", .cool)
                }
            }
            numberRow("Sky brightness", \.lighting.skyBrightness, range: Lighting.skyBrightnessRange, slider: 0...2)
            LabeledContent("Sky") {
                HStack(spacing: 6) {
                    colourSwatch("Sky Horizon", \.lighting.skyHorizon, range: Lighting.colourRange)
                    colourSwatch("Sky Zenith", \.lighting.skyZenith, range: Lighting.colourRange)
                }
            }
            LabeledContent("Bounces") {
                Stepper(value: bounces, in: Lighting.bounceRange) {
                    Text("\(state.scene.lighting.bounces)").monospacedDigit()
                }
                .accessibilityLabel("Bounces")
            }
        }
    }

    /// The sky and bounces back to their defaults; the lights stay (their own section).
    private func resetSky() {
        var lighting = state.scene.lighting
        let defaults = Lighting()
        lighting.skyBrightness = defaults.skyBrightness
        lighting.skyHorizon = defaults.skyHorizon
        lighting.skyZenith = defaults.skyZenith
        lighting.bounces = defaults.bounces
        state.set(\.lighting, to: lighting, actionName: "Reset Sky")
    }

    /// Sets the sun and sky colours in one undo step.
    private func lightColoursButton(_ name: String, _ colours: Lighting.Colours) -> some View {
        Button(name) {
            FileMenu.afterEditing { state.set(\.lighting.colours, to: colours, actionName: "\(name) Light") }
        }
        .help("Sets the sun and sky colors to \(name.lowercased()) light")
    }

    private var bounces: Binding<Int> {
        sceneValue(\.lighting.bounces, actionName: "Change Bounces") { $0.clamped(to: Lighting.bounceRange) }
    }
}
