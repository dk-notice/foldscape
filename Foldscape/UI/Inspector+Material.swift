import SwiftUI

/// The material: the colour sources of `Material` (fold planes and trap banding, or the
/// gradient; then slope), each with its colours (`ColourSwatch`) and amounts. Every change goes through
/// `AppState.setMaterial`, so it can be undone. Only the planes in use show a swatch; the
/// others keep their colours for when planes are added.
extension Inspector {
    var materialSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Material", isExpanded: $showsMaterial, reset: { state.setMaterial(Material(), actionName: "Reset Material") }) {
            LabeledContent("Coloring") { colouringPicker }
            // A blend between the two (mixer, timeline, Keep Mix) shows both sets of rows.
            if material.gradientAmount < 1 {
                LabeledContent("Plane colors") {
                    HStack(spacing: 4) {
                        ForEach(0..<min(state.scene.fractal.planes.count, Material.planeColourCount), id: \.self) { index in
                            planeSwatch(index)
                        }
                    }
                }
                materialRow("Fold color", \.foldAmount, Material.amountRange)
                materialRow("Fold detail", \.foldDetail, Material.amountRange)
                LabeledContent("Banding") {
                    HStack(spacing: 4) {
                        swatch("Banding Dark", \.dark)
                        swatch("Banding Light", \.light)
                    }
                }
            }
            if material.gradientAmount > 0 { gradientRows }
            LabeledContent("Top color") { swatch("Top Color", \.top) }
            materialRow("Slope amount", \.slopeAmount, Material.amountRange)
            materialRow("Slope angle", \.slopeAngle, Material.slopeAngleRange, unit: "°")
        }
    }

    /// Strongest plane (gradient amount 0) or Gradient (1). A blend part-way between shows a
    /// third choice, Mixed, selected. A switch rather than a pop-up: it fits the panel and shows both choices at once.
    private var colouringPicker: some View {
        Picker("Coloring", selection: Binding<Double?>(
            get: { [0, 1].contains(state.scene.material.gradientAmount) ? state.scene.material.gradientAmount : nil },
            set: { newValue in
                guard let newValue else { return }
                var material = state.scene.material
                material.gradientAmount = newValue
                state.setMaterial(material, actionName: "Change Coloring")
            })) {
            Text("Planes").tag(Double?.some(0))
            Text("Gradient").tag(Double?.some(1))
            // Only while a blend has left the two looks crossfaded (Keep Mix part-way).
            if ![0, 1].contains(state.scene.material.gradientAmount) { Text("Mixed").tag(Double?.none) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .help("Planes: each patch takes the color of the fold plane that mirrored it most. Gradient: colors run in smooth bands that follow the form.")
    }

    /// The gradient: a preview of the ramp, its colours and how many, the named sets, repeat and offset.
    @ViewBuilder private var gradientRows: some View {
        let material = state.scene.material.clamped()
        LabeledContent("Gradient") { GradientStrip(material: material) }
        LabeledContent("Colors") {
            HStack(spacing: 4) {
                ForEach(0..<material.gradientCount, id: \.self) { index in gradientSwatch(index) }
                Spacer(minLength: 0)
                Stepper("Number of gradient colors", value: gradientCount, in: Material.gradientCountRange)
                    .labelsHidden()
                    .help("Number of gradient colors")
            }
        }
        LabeledContent("Sets") {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(GradientSet.featured.prefix(3), id: \.name) { gradientSetButton($0) }
                }
                HStack(spacing: 4) {
                    ForEach(GradientSet.featured.dropFirst(3), id: \.name) { gradientSetButton($0) }
                    Button("From planes") {
                        var material = state.scene.material
                        material.applyPlaneColoursToGradient(planeCount: state.scene.fractal.planes.count)
                        state.setMaterial(material, actionName: "Gradient from Plane Colors")
                    }
                    .help("Uses the plane colors in use as the gradient")
                }
                // Its own row, so the rows above keep the width they had.
                Menu("More sets") {
                    ForEach(GradientSet.more, id: \.name) { set in
                        Button(set.name) { applyGradientSet(set) }
                    }
                }
                .fixedSize()
                .help("Twelve more gradient sets")
            }
            .controlSize(.small)
        }
        materialRow("Repeat", \.gradientRepeat, Material.gradientRepeatRange)
        materialRow("Offset", \.gradientOffset, Material.gradientOffsetRange)
    }

    private func gradientSetButton(_ set: GradientSet) -> some View {
        Button(set.name) { applyGradientSet(set) }
            .help("Sets the gradient colors to \(set.name)")
    }

    /// Writes a named set's colours into the gradient, as one undo step.
    private func applyGradientSet(_ set: GradientSet) {
        var material = state.scene.material
        material.applyGradient(set.colours)
        state.setMaterial(material, actionName: "\(set.name) Gradient")
    }

    private var gradientCount: Binding<Int> {
        Binding(get: { state.scene.material.clamped().gradientCount },
                set: { newValue in
                    var material = state.scene.material.clamped()
                    material.gradientCount = newValue.clamped(to: Material.gradientCountRange)
                    state.setMaterial(material, actionName: "Change Number of Gradient Colors")
                })
    }

    /// Gradient colour `index`'s swatch (the list is always full length once clamped).
    private func gradientSwatch(_ index: Int) -> some View {
        let title = "Gradient Color \(index + 1)"
        let actionName = "Change \(title)"
        return ColourSwatch(
            label: title,
            colour: state.scene.material.clamped().gradientColours[index],
            set: { newValue in
                var material = state.scene.material.clamped()
                material.gradientColours[index] = newValue.clampedComponents(to: Material.colourRange)
                state.setMaterial(material, actionName: actionName)
            },
            onDrag: drag(actionName))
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
        let title = "Plane \(index + 1) Color"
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
