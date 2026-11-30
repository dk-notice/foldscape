import SwiftUI

/// The lens: aperture and focus. Part of the scene, so every change is undoable (through
/// `AppState.setLens`). Both values are relative (see `Lens`); the readout below them gives
/// the focus distance in world units for the camera as it is now.
extension Inspector {
    var lensSection: some View {
        InspectorSection(title: "Lens", isExpanded: $showsLens, reset: { state.setLens(Lens(), actionName: "Reset Lens") }) {
            // Shown as a percentage: 1 % is a lens whose radius is a hundredth of the focus
            // distance, which already blurs the far background by tens of pixels; 2 % turns
            // most of the default view to soft patches, so the slider stops there.
            lensRow("Aperture", get: { $0.aperture * 100 }, set: { $0.aperture = $1 / 100 },
                    range: Lens.apertureRange.lowerBound * 100...Lens.apertureRange.upperBound * 100,
                    slider: 0...2, unit: "%")
            lensRow("Focus", get: { $0.focus }, set: { $0.focus = $1 },
                    range: Lens.focusRange, slider: 0.1...10, scale: .logarithmic, unit: "×")
            LabeledContent("Focus distance",
                           value: state.scene.lens.focusDistance(cameraDistance: state.scene.camera.distance)
                               .formatted(.number.precision(.significantDigits(1...4))))
            LabeledContent("") {
                Text("Double-click the picture to focus there.")
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// One lens number, clamped to `range`, written through `setLens` so it can be undone.
    private func lensRow(_ label: String, get: @escaping (Lens) -> Double,
                         set: @escaping (inout Lens, Double) -> Void,
                         range: ClosedRange<Double>, slider: ClosedRange<Double>,
                         scale: SliderRow.Scale = .linear, unit: String) -> some View {
        let actionName = "Change \(label)"
        return SliderRow(
            label: label,
            value: Binding(get: { get(state.scene.lens) },
                           set: { newValue in
                               var lens = state.scene.lens
                               set(&lens, newValue.clamped(to: range))
                               state.setLens(lens, actionName: actionName)
                           }),
            sliderRange: slider,
            scale: scale,
            format: .number.precision(.significantDigits(1...3)),
            unit: unit,
            onDrag: drag(actionName))
    }
}
