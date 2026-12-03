import SwiftUI

/// The sky, the light's colors, the sun's halo (step 25a) and bounces (step 23b moved the sun to the Lights section).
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
            numberRow("Sky brightness", \.lighting.skyBrightness, range: Lighting.skyBrightnessRange, slider: 0...2,
                      scale: .curved)
            LabeledContent("Sky") {
                HStack(spacing: 6) {
                    colourSwatch("Sky Horizon", \.lighting.skyHorizon, range: Lighting.colourRange)
                    colourSwatch("Sky Zenith", \.lighting.skyZenith, range: Lighting.colourRange)
                }
            }
            numberRow("Halo", \.lighting.haloStrength, range: Lighting.haloStrengthRange, slider: 0...5,
                      actionName: "Change Halo")
                .help("The glow around the sun, in the sky and in fog. 0 is off")
            numberRow("Halo size", \.lighting.haloSize, range: Lighting.haloSizeRange, slider: 2...45, unit: "°",
                      actionName: "Change Halo Size")
                .help("How far from the sun the halo is half as bright")
            LabeledContent("Bounces") {
                Stepper(value: bounces, in: Lighting.bounceRange) {
                    Text("\(state.scene.lighting.bounces)").monospacedDigit()
                }
                .accessibilityLabel("Bounces")
            }
        }
    }

    /// The sky, halo and bounces back to their defaults; the lights stay (their own section).
    private func resetSky() {
        var lighting = state.scene.lighting
        let defaults = Lighting()
        lighting.skyBrightness = defaults.skyBrightness
        lighting.skyHorizon = defaults.skyHorizon
        lighting.skyZenith = defaults.skyZenith
        lighting.haloStrength = defaults.haloStrength
        lighting.haloSize = defaults.haloSize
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
