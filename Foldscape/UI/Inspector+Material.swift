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
                        planeSwatch(index)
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

    /// Plane `index`'s swatch. Guarded like the fold plane rows: a material that somehow has
    /// fewer colours shows the default and gains the colour when edited.
    private func planeSwatch(_ index: Int) -> some View {
        let title = "Plane \(index + 1) Colour"
        let actionName = "Change \(title)"
        let colours = state.scene.material.planeColours
        return ColourSwatch(
            label: title,
            colour: colours.indices.contains(index) ? colours[index] : Material.defaultPlaneColours[index],
            set: { newValue in
                var material = state.scene.material.clamped()  // pads the list to every plane
                material.planeColours[index] = newValue.clampedComponents(to: Material.colourRange)
                state.setMaterial(material, actionName: actionName)
            },
            onDrag: drag(actionName))
    }
}
