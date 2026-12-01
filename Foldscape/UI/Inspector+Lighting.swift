import SwiftUI

/// The light: sun position, size, brightness and colour, sky brightness and colours, bounces.
/// Part of the scene, so every change is undoable (through `AppState.setLighting`).
extension Inspector {
    var lightingSection: some View {
        InspectorSection(title: "Light", isExpanded: $showsLighting, reset: { state.setLighting(Lighting(), actionName: "Reset Light") }) {
            lightingRow("Sun azimuth", \.sunAzimuth, Lighting.sunAzimuthRange,
                        slider: Lighting.sunAzimuthRange, unit: "°")
            lightingRow("Sun elevation", \.sunElevation, Lighting.sunElevationRange,
                        slider: 0...90, unit: "°")
            lightingRow("Sun size", \.sunSize, Lighting.sunSizeRange, slider: 0...15, unit: "°")
            lightingRow("Sun brightness", \.sunBrightness, Lighting.sunBrightnessRange, slider: 0...8)
            LabeledContent("Colors") {
                HStack(spacing: 6) {
                    lightColoursButton("Warm", .warm)
                    lightColoursButton("Neutral", .neutral)
                    lightColoursButton("Cool", .cool)
                }
            }
            LabeledContent("Sun color") { lightingSwatch("Sun Color", \.sunColour) }
            lightingRow("Sky brightness", \.skyBrightness, Lighting.skyBrightnessRange, slider: 0...2)
            LabeledContent("Sky") {
                HStack(spacing: 6) {
                    lightingSwatch("Sky Horizon", \.skyHorizon)
                    lightingSwatch("Sky Zenith", \.skyZenith)
                }
            }
            LabeledContent("Bounces") {
                Stepper(value: bounces, in: Lighting.bounceRange) {
                    Text("\(state.scene.lighting.bounces)").monospacedDigit()
                }
            }
        }
    }

    /// One lighting number, clamped to `range`, written through `setLighting` so it can be undone.
    private func lightingRow(_ label: String, _ keyPath: WritableKeyPath<Lighting, Double>,
                             _ range: ClosedRange<Double>, slider: ClosedRange<Double>,
                             unit: String = "") -> some View {
        let actionName = "Change \(label)"
        return SliderRow(
            label: label,
            value: Binding(get: { state.scene.lighting[keyPath: keyPath] },
                           set: { newValue in
                               var lighting = state.scene.lighting
                               lighting[keyPath: keyPath] = newValue.clamped(to: range)
                               state.setLighting(lighting, actionName: actionName)
                           }),
            sliderRange: slider,
            format: unit == "°" ? degrees : .number.precision(.fractionLength(0...3)),
            unit: unit,
            onDrag: drag(actionName))
    }

    /// A colour swatch for one light colour; `title` names it in the popover and in undo.
    private func lightingSwatch(_ title: String, _ keyPath: WritableKeyPath<Lighting, SIMD3<Double>>) -> some View {
        let actionName = "Change \(title)"
        return ColourSwatch(
            label: title,
            colour: state.scene.lighting[keyPath: keyPath],
            set: { newValue in
                var lighting = state.scene.lighting
                lighting[keyPath: keyPath] = newValue.clampedComponents(to: Lighting.colourRange)
                state.setLighting(lighting, actionName: actionName)
            },
            onDrag: drag(actionName))
    }

    /// Sets the sun and sky colours in one undo step.
    private func lightColoursButton(_ name: String, _ colours: Lighting.Colours) -> some View {
        Button(name) {
            var lighting = state.scene.lighting
            lighting.colours = colours
            state.setLighting(lighting, actionName: "\(name) Light")
        }
        .help("Sets the sun and sky colors to \(name.lowercased()) light")
    }

    private var bounces: Binding<Int> {
        Binding(get: { state.scene.lighting.bounces },
                set: { newValue in
                    var lighting = state.scene.lighting
                    lighting.bounces = newValue.clamped(to: Lighting.bounceRange)
                    state.setLighting(lighting, actionName: "Change Bounces")
                })
    }
}
