import SwiftUI

/// The material: the three colour sources of `Material` (fold planes, trap banding, slope),
/// each with its colours (`ColourSwatch`) and amounts. Every change goes through
/// `AppState.setMaterial`, so it can be undone. Only the planes in use show a swatch; the
/// others keep their colours for when planes are added.
extension Inspector {
    var materialSection: some View {
        Section(isExpanded: $showsMaterial) {
            LabeledContent("Plane colours") {
                HStack(spacing: 4) {
                    ForEach(0..<min(state.scene.fractal.planes.count, Material.planeColourCount), id: \.self) { index in
                        swatch("Plane \(index + 1) Colour", planeColour(index))
                    }
                }
            }
            materialRow("Fold colour", \.foldAmount, Material.amountRange)
            materialRow("Fold detail", \.foldDetail, Material.amountRange)
            LabeledContent("Banding") {
                HStack(spacing: 4) {
                    swatch("Banding Dark", \.dark)
                    swatch("Banding Light", \.light)
                }
            }
            LabeledContent("Top colour") { swatch("Top Colour", \.top) }
            materialRow("Slope amount", \.slopeAmount, Material.amountRange)
            materialRow("Slope angle", \.slopeAngle, Material.slopeAngleRange, unit: "°")
        } header: {
            header("Material") { state.setMaterial(Material(), actionName: "Reset Material") }
        }
    }

    /// One material number, clamped to `range`, written through `setMaterial` so it can be undone.
    private func materialRow(_ label: String, _ keyPath: WritableKeyPath<Material, Double>,
                             _ range: ClosedRange<Double>, unit: String = "") -> some View {
        let actionName = "Change \(label)"
        return SliderRow(
            label: label,
            value: Binding(get: { state.scene.material[keyPath: keyPath] },
                           set: { newValue in
                               var material = state.scene.material
                               material[keyPath: keyPath] = newValue.clamped(to: range)
                               state.setMaterial(material, actionName: actionName)
                           }),
            sliderRange: range,
            format: unit == "°" ? degrees : .number.precision(.fractionLength(0...3)),
            unit: unit,
            onDrag: drag(actionName))
    }

    /// A colour swatch for one material colour; `title` names it in the popover and in undo.
    private func swatch(_ title: String, _ keyPath: WritableKeyPath<Material, SIMD3<Double>>) -> some View {
        let actionName = "Change \(title)"
        return ColourSwatch(
            label: title,
            colour: state.scene.material[keyPath: keyPath],
            set: { newValue in
                var material = state.scene.material
                material[keyPath: keyPath] = newValue.clampedComponents(to: Material.colourRange)
                state.setMaterial(material, actionName: actionName)
            },
            onDrag: drag(actionName))
    }

    private func planeColour(_ index: Int) -> WritableKeyPath<Material, SIMD3<Double>> {
        \Material.planeColours[index]
    }
}
