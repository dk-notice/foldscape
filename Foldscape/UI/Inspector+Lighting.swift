import SwiftUI

/// The light: sun position, size, brightness and colour, sky brightness and colours, bounces.
/// Part of the scene, so every change is undoable (through `AppState.set`).
extension Inspector {
    var lightingSection: some View {
        InspectorSection(title: "Light", isExpanded: $showsLighting, reset: { state.set(\.lighting, to: Lighting(), actionName: "Reset Light") }) {
            numberRow("Sun azimuth", \.lighting.sunAzimuth, range: Lighting.sunAzimuthRange,
                      slider: Lighting.sunAzimuthRange, unit: "°")
            numberRow("Sun elevation", \.lighting.sunElevation, range: Lighting.sunElevationRange,
                      slider: 0...90, unit: "°")
            // Xcode puts a checkbox's label beside it, in the right column.
            LabeledContent("") {
                Toggle("Follows camera", isOn: Binding(
                    get: { state.scene.lighting.sunFollowsCamera },
                    // After a half-typed azimuth is sent, so the switch keeps the typed sun.
                    set: { follows in FileMenu.afterEditing { state.setSunFollowsCamera(follows) } }))
                    .help("Turn the sun with the camera as it orbits, so the picture stays lit from the same side. Azimuth is then measured from the camera: 0 is behind it.")
            }
            numberRow("Sun size", \.lighting.sunSize, range: Lighting.sunSizeRange, slider: 0...15, unit: "°")
            numberRow("Sun brightness", \.lighting.sunBrightness, range: Lighting.sunBrightnessRange, slider: 0...8)
            LabeledContent("Colors") {
                HStack(spacing: 6) {
                    lightColoursButton("Warm", .warm)
                    lightColoursButton("Neutral", .neutral)
                    lightColoursButton("Cool", .cool)
                }
            }
            LabeledContent("Sun color") { colourSwatch("Sun Color", \.lighting.sunColour, range: Lighting.colourRange) }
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
