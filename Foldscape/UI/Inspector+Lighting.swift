import SwiftUI

/// The light: sun position, size and brightness, sky brightness, bounces. Part of the scene,
/// so every change is undoable (through `AppState.setLighting`). Colours have no controls yet:
/// a colour picker reports a stream of changes with no clear start and end, which doesn't fit
/// one-drag-one-undo-step; they're editable in a saved file.
extension Inspector {
    var lightingSection: some View {
        Section {
            lightingRow("Sun azimuth", \.sunAzimuth, Lighting.sunAzimuthRange,
                        slider: Lighting.sunAzimuthRange, unit: "°")
            lightingRow("Sun elevation", \.sunElevation, Lighting.sunElevationRange,
                        slider: 0...90, unit: "°")
            lightingRow("Sun size", \.sunSize, Lighting.sunSizeRange, slider: 0...15, unit: "°")
            lightingRow("Sun brightness", \.sunBrightness, Lighting.sunBrightnessRange, slider: 0...8)
            lightingRow("Sky brightness", \.skyBrightness, Lighting.skyBrightnessRange, slider: 0...2)
            LabeledContent("Bounces") {
                Stepper(value: bounces, in: Lighting.bounceRange) {
                    Text("\(state.scene.lighting.bounces)").monospacedDigit()
                }
            }
        } header: {
            header("Light") { state.setLighting(Lighting(), actionName: "Reset Light") }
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

    private var bounces: Binding<Int> {
        Binding(get: { state.scene.lighting.bounces },
                set: { newValue in
                    var lighting = state.scene.lighting
                    lighting.bounces = newValue.clamped(to: Lighting.bounceRange)
                    state.setLighting(lighting, actionName: "Change Bounces")
                })
    }
}
