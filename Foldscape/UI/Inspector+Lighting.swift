import SwiftUI

/// The light: sun position, size, brightness and colour, sky brightness and colours, bounces.
/// Part of the scene, so every change is undoable (through `AppState.set`).
extension Inspector {
    var lightingSection: some View {
        InspectorSection(title: "Light", isExpanded: $showsLighting, reset: { state.set(\.lighting, to: Lighting(), actionName: "Reset Light") }) {
            // The ball replaces the two angles' sliders (step 21b); the boxes stay for exact numbers.
            LabeledContent("Sun") {
                // The ball has no text, so without this the label would sit at its bottom edge.
                LightBall(state: state).alignmentGuide(.firstTextBaseline) { $0.height / 2 + 4 }
            }
            // The ball's two hidden meanings, said once on screen (owner asked, step 21b).
            LabeledContent("") {
                Text("Solid dot: sun in front. Hollow: behind the shape. Double-click the dot to flip it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            angleRow("Sun azimuth", \.lighting.sunAzimuth, range: Lighting.sunAzimuthRange)
            angleRow("Sun elevation", \.lighting.sunElevation, range: Lighting.sunElevationRange)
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

    /// A number box in degrees, without a slider.
    private func angleRow(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                          range: ClosedRange<Double>) -> some View {
        angleRow(label, value: sceneValue(keyPath, actionName: "Change \(label)") { $0.clamped(to: range) })
    }

    /// A number box in degrees over any binding (it clamps and records the undo step).
    func angleRow(_ label: String, value: Binding<Double>) -> some View {
        LabeledContent(label) {
            HStack(spacing: 2) {
                NumberField(label: label, value: value,
                            format: .number.precision(.fractionLength(0...2)))
                    .frame(width: 70)
                Text("°").foregroundStyle(.secondary)
            }
        }
    }

    private var bounces: Binding<Int> {
        sceneValue(\.lighting.bounces, actionName: "Change Bounces") { $0.clamped(to: Lighting.bounceRange) }
    }
}
