import SwiftUI

/// The sky, the light's colors, the sun's halo (step 25a) and bounces (step 23b moved the sun to the Lights section).
/// Part of the scene, so every change is undoable (through `AppState.set`).
extension Inspector {
    var skySection: some View {
        InspectorSection(title: "Sky", isExpanded: $showsSky, reset: resetSky) {
            row("Colors", help: "Quick moods: each sets the sun's and the sky's colors together.") {
                HStack(spacing: 6) {
                    lightColoursButton("Warm", .warm)
                    lightColoursButton("Neutral", .neutral)
                    lightColoursButton("Cool", .cool)
                }
            }
            numberRow("Sky brightness", \.lighting.skyBrightness, range: Lighting.skyBrightnessRange, bar: .skyBrightness,
                      help: "How bright the sky is. The sky lights the scene too, filling in the shadows; 0 leaves only the lights, against black.")
            row("Sky", help: "The sky's colors near the horizon and overhead. Its light takes these colors, so they tint the shadows too.") {
                HStack(spacing: 6) {
                    colourSwatch("Sky Horizon", \.lighting.skyHorizon, range: Lighting.colourRange)
                    colourSwatch("Sky Zenith", \.lighting.skyZenith, range: Lighting.colourRange)
                }
            }
            numberRow("Halo", \.lighting.haloStrength, range: Lighting.haloStrengthRange, bar: .halo,
                      actionName: "Change Halo",
                      help: "A glow around the sun, in the sky and in fog. 0: off.")
            numberRow("Halo size", \.lighting.haloSize, range: Lighting.haloSizeRange, bar: .haloSize, unit: "°",
                      actionName: "Change Halo Size",
                      help: "How far the sun's glow spreads: the angle from the sun where it is half as bright.")
            row("Bounces", help: "How many times light bounces between surfaces. More: deep crevices and insides fill with light, but the picture takes longer to clear.") {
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
    }

    private var bounces: Binding<Int> {
        sceneValue(\.lighting.bounces, actionName: "Change Bounces") { $0.clamped(to: Lighting.bounceRange) }
    }
}
