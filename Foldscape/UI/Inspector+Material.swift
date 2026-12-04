import SwiftUI

/// The material: the colour sources of `Material` (fold planes and trap banding, or the
/// gradient; then slope), each with its colours (`ColourSwatch`) and amounts. Every change goes through
/// `AppState.set`, so it can be undone. Only the planes in use show a swatch; the
/// others keep their colours for when planes are added.
extension Inspector {
    var materialSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Material", isExpanded: $showsMaterial, reset: { state.set(\.material, to: Material(), actionName: "Reset Material") }) {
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
                numberRow("Fold color", \.material.foldAmount, range: Material.amountRange, slider: Material.amountRange)
                numberRow("Fold detail", \.material.foldDetail, range: Material.amountRange, bar: .foldDetail)
                LabeledContent("Banding") {
                    HStack(spacing: 4) {
                        colourSwatch("Banding Dark", \.material.dark, range: Material.colourRange)
                        colourSwatch("Banding Light", \.material.light, range: Material.colourRange)
                    }
                }
            }
            if material.gradientAmount > 0 { gradientRows }
            LabeledContent("Top color") { topSwatch }
            numberRow("Slope amount", \.material.slopeAmount, range: Material.amountRange, bar: .slopeAmount)
            numberRow("Slope angle", \.material.slopeAngle, range: Material.slopeAngleRange,
                      bar: .slopeAngle, unit: "°")
            LabeledContent("Material") { materialPresetMenu }
            toggleRow("Roughness and Metal per color", isOn: material.finishPerColour,
                      help: "Each color gets its own Roughness and Metal, set in its swatch: gold veins in matte stone. The coat stays one for the whole surface.") { on in
                state.set(\.material, to: state.scene.material.withFinishPerColour(on),
                          actionName: on ? "Roughness and Metal per Color" : "One Roughness and Metal")
            }
            let perColourHelp = material.finishPerColour ? " With Roughness and Metal per color on, this is only the banding's (Planes, Fold color below 1)." : ""
            numberRow("Roughness", \.material.roughness, range: Material.amountRange, bar: .roughness)
                .help("1 is matte, like chalk. Lower gives a shine, sharper towards 0 (polished).\(perColourHelp)")
                .disabled(!material.surfaceFinishShows)
            numberRow("Metal", \.material.metal, range: Material.amountRange, bar: .metal)
                .help("0 is stone, plastic or paint: a colorless shine over the color. 1 is metal: the reflection takes the surface color.\(perColourHelp)")
                .disabled(!material.surfaceFinishShows)
            numberRow("Glitter smoothing", \.material.glitterSmoothing, range: Material.amountRange, bar: .glitterSmoothing)
                .help("Calms the sparkle of a shiny surface whose detail is finer than a pixel, so the picture settles in fewer samples. Higher is calmer, and a little darker and softer. Does nothing when no color in use shines and there is no coat.")
                .disabled(!material.hasShine(planeCount: state.scene.fractal.planes.count))
            numberRow("Coat", \.material.coat, range: Material.amountRange, bar: .coat)
                .help("A clear glossy layer over the surface, like lacquer or glaze. 0 is none.")
            numberRow("Coat roughness", \.material.coatRoughness, range: Material.amountRange, bar: .coatRoughness)
                .help("How sharp the coat's reflections are: 0 is polished. The surface under it keeps its own Roughness.")
                .disabled(material.coat <= 0)
        }
    }

    /// Strongest plane (gradient amount 0) or Gradient (1). A blend part-way between shows a
    /// third choice, Mixed, selected. A switch rather than a pop-up: it fits the panel and shows both choices at once.
    private var colouringPicker: some View {
        Picker("Coloring", selection: Binding<Double?>(
            get: { [0, 1].contains(state.scene.material.gradientAmount) ? state.scene.material.gradientAmount : nil },
            set: { newValue in
                guard let newValue else { return }
                state.set(\.material.gradientAmount, to: newValue, actionName: "Change Coloring")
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

    /// The named materials (`MaterialPreset`): finishes, which keep the colors, then metals,
    /// which also set one plain color. Each is one undo step.
    private var materialPresetMenu: some View {
        Menu("Choose") {
            ForEach(MaterialPreset.finishes, id: \.name) { materialPresetButton($0) }
            Divider()
            ForEach(MaterialPreset.metals, id: \.name) { materialPresetButton($0) }
        }
        .fixedSize()
        .controlSize(.small)
        .help("Sets how the surface reflects (Roughness, Metal, Coat, Coat roughness). The metals below the line also replace the coloring with their own color.")
    }

    private func materialPresetButton(_ preset: MaterialPreset) -> some View {
        Button(preset.name) {
            FileMenu.afterEditing {
                state.set(\.material, to: state.scene.material.applying(preset), actionName: "\(preset.name) Material")
            }
        }
    }

    /// The gradient: a preview of the ramp, its colours and how many, the named sets, repeat and offset.
    @ViewBuilder private var gradientRows: some View {
        let material = state.scene.material.clamped()
        LabeledContent("Gradient") { GradientStrip(material: material) }
        LabeledContent("Colors") {
            HStack(spacing: 4) {
                ForEach(0..<material.gradientCount, id: \.self) { index in
                    gradientSwatch(index, colour: material.gradientColours[index])
                }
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
                        FileMenu.afterEditing {
                            var material = state.scene.material
                            material.applyPlaneColoursToGradient(planeCount: state.scene.fractal.planes.count)
                            state.set(\.material, to: material, actionName: "Gradient from Plane Colors")
                        }
                    }
                    .help("Uses the plane colors in use as the gradient")
                }
                // Its own row, so the rows above keep the width they had.
                Menu("More sets") {
                    ForEach(GradientSet.more, id: \.name) { set in
                        Button(set.name) { FileMenu.afterEditing { applyGradientSet(set) } }
                    }
                }
                .fixedSize()
                .help("Twelve more gradient sets")
            }
            .controlSize(.small)
        }
        numberRow("Repeat", \.material.gradientRepeat, range: Material.gradientRepeatRange, bar: .gradientRepeat)
        numberRow("Offset", \.material.gradientOffset, range: Material.gradientOffsetRange, slider: Material.gradientOffsetRange)
    }

    private func gradientSetButton(_ set: GradientSet) -> some View {
        Button(set.name) { FileMenu.afterEditing { applyGradientSet(set) } }
            .help("Sets the gradient colors to \(set.name)")
    }

    /// Writes a named set's colours into the gradient, as one undo step.
    private func applyGradientSet(_ set: GradientSet) {
        var material = state.scene.material
        material.applyGradient(set.colours)
        state.set(\.material, to: material, actionName: "\(set.name) Gradient")
    }

    private var gradientCount: Binding<Int> {
        Binding(get: { state.scene.material.clamped().gradientCount },
                set: { newValue in
                    var material = state.scene.material.clamped()
                    material.gradientCount = newValue.clamped(to: Material.gradientCountRange)
                    state.set(\.material, to: material, actionName: "Change Number of Gradient Colors")
                })
    }

    /// Gradient colour `index`'s swatch, showing `colour` (from the clamped material, whose list
    /// is always full length).
    private func gradientSwatch(_ index: Int, colour: SIMD3<Double>) -> some View {
        let title = "Gradient Color \(index + 1)"
        let actionName = "Change \(title)"
        return ColourSwatch(
            label: title,
            colour: colour,
            set: { newValue in
                var material = state.scene.material.clamped()
                material.gradientColours[index] = newValue.clampedComponents(to: Material.colourRange)
                state.set(\.material, to: material, actionName: actionName)
            },
            onDrag: drag(actionName),
            finish: finishEditing(\.gradientFinishes[index], title: title))
    }

    /// The top color's swatch.
    private var topSwatch: some View {
        let title = "Top Color"
        let actionName = "Change \(title)"
        return ColourSwatch(
            label: title,
            colour: state.scene.material.top,
            set: { state.set(\.material.top, to: $0.clampedComponents(to: Material.colourRange), actionName: actionName) },
            onDrag: drag(actionName),
            finish: finishEditing(\.topFinish, title: title))
    }

    /// A color's own Roughness and Metal for its swatch (step 33b), or nil while the surface
    /// has one for every color. Each change is one undo step: "Change Plane 2 Color Metal".
    private func finishEditing(_ keyPath: WritableKeyPath<Material, Finish>, title: String) -> ColourSwatch.FinishEditing? {
        let material = state.scene.material.clamped()  // every list full length
        guard material.finishPerColour else { return nil }
        return ColourSwatch.FinishEditing(
            finish: material[keyPath: keyPath],
            set: { finish, name in
                var material = state.scene.material.clamped()
                material[keyPath: keyPath] = finish.clamped()
                state.set(\.material, to: material, actionName: "Change \(title) \(name)")
            },
            onDrag: { name in drag("Change \(title) \(name)") })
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
                state.set(\.material, to: material, actionName: actionName)
            },
            onDrag: drag(actionName),
            finish: finishEditing(\.planeFinishes[index], title: title))
    }
}
