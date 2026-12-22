import SwiftUI

/// The Surface tab's Finish section (step 34a split it from the colors): how the surface
/// reflects. The Material menu (`MaterialPreset`), Roughness and Metal for the whole surface or
/// per color (each color's own is in its swatch, `Inspector+Colour.swift`), Glitter smoothing
/// and the clear coat. Every change goes through `AppState.set`, so it can be undone.
extension Inspector {
    var finishSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Finish", isExpanded: $showsFinish, reset: {
            state.change(\.material, actionName: "Reset Finish") { $0 = $0.withDefaultFinish() }
        }, status: InspectorStatus.finish(material),
                                marks: ["material.finishPerColour", "material.roughness", "material.metal", "material.glitterSmoothing",
                   "material.coat", "material.coatRoughness",
                   "material.roughnessDriver", "material.metalDriver", "material.coatDriver",
                   "material.emissionDriver", "material.emissionDriverColour"]) {
            row("Material", help: "Ready-made finishes, from chalk to car paint: each sets Roughness, Metal and the coat for the whole surface. Metals under the line also paint the shape one color.") {
                VStack(alignment: .leading, spacing: 5) {
                    // Plain HStacks (rather than LazyVGrid) keep firstTextBaseline on the top row
                    // so the "Material" label aligns with the first row of chips like Sets does.
                    HStack(spacing: 4) {
                        ForEach(MaterialPreset.quickChips.prefix(3), id: \.name) { preset in
                            materialChipButton(preset, isSelected: material.matches(preset))
                        }
                    }
                    HStack(spacing: 4) {
                        ForEach(MaterialPreset.quickChips.dropFirst(3), id: \.name) { preset in
                            materialChipButton(preset, isSelected: material.matches(preset))
                        }
                    }
                    materialPresetMenu
                }
            }
            toggleRow("Roughness and Metal per color", isOn: material.finishPerColour,
                      help: "Gives each color its own Roughness and Metal, set in its swatch: gold veins in matte stone. The coat stays one for the whole surface.") { on in
                state.change(\.material, actionName: on ? "Roughness and Metal per Color" : "One Roughness and Metal") {
                    $0 = $0.withFinishPerColour(on)
                }
            }
            .marked("material.finishPerColour")
            // With a finish per color, these two set only the banding's, and are greyed out
            // when no banding shows (or when a decoupled driver overrides that channel).
            let perColourHelp = material.finishPerColour ? " Per color on: only the banding's." : ""
            numberRow("Roughness", \.material.roughness, range: Material.amountRange, bar: .roughness,
                      help: Self.roughnessHelp + perColourHelp)
                .disabled(!material.surfaceFinishShows || material.roughnessDriver.isEnabled)
                .marked("material.roughness")
            numberRow("Metal", \.material.metal, range: Material.amountRange, bar: .metal,
                      help: Self.metalHelp + perColourHelp)
                .disabled(!material.surfaceFinishShows || material.metalDriver.isEnabled)
                .marked("material.metal")
            numberRow("Coat", \.material.coat, range: Material.amountRange, bar: .coat,
                      help: "A clear glossy layer over the surface, like lacquer or glaze; the color under it looks deeper. 0: none.")
                .disabled(material.coatDriver.isEnabled)
                .marked("material.coat")
            numberRow("Coat roughness", \.material.coatRoughness, range: Material.amountRange, bar: .coatRoughness,
                      help: "How sharp the coat's reflections are: 0 is polished. The surface under it keeps its own Roughness. Grayed out while nothing has a coat.")
                .disabled(!material.coatRoughnessShows)
                .marked("material.coatRoughness")
            InspectorDisclosure(
                title: "Material drivers",
                summary: InspectorStatus.materialDrivers(material),
                animatedPaths: ["material.roughnessDriver", "material.metalDriver", "material.coatDriver",
                                "material.emissionDriver", "material.emissionDriverColour"],
                isExpanded: $showsFinishDrivers,
                help: "Drive Roughness, Metal, Coat, and Emission from independent structural signals (such as Curvature or Creases) separate from base Color."
            ) {
                materialDriverRows(
                    label: "Roughness",
                    key: "roughnessDriver",
                    keyPath: \.material.roughnessDriver,
                    valueRange: Material.amountRange,
                    valueBar: .roughness,
                    driverHelp: "Drives surface Roughness independently of base Color (for example, Curvature for polished worn edges on matte stone)."
                )
                materialDriverRows(
                    label: "Metal",
                    key: "metalDriver",
                    keyPath: \.material.metalDriver,
                    valueRange: Material.amountRange,
                    valueBar: .metal,
                    driverHelp: "Drives metallic sheen independently of base Color (for example, Creases or Cavity for metallic veins and dust)."
                )
                materialDriverRows(
                    label: "Coat",
                    key: "coatDriver",
                    keyPath: \.material.coatDriver,
                    valueRange: Material.amountRange,
                    valueBar: .coat,
                    driverHelp: "Drives clear-coat thickness independently of base Color (for example, Cavity or Strata for wet glazed hollows)."
                )
                materialDriverRows(
                    label: "Emission",
                    key: "emissionDriver",
                    keyPath: \.material.emissionDriver,
                    valueRange: Material.emissionRange,
                    valueBar: .emission,
                    driverHelp: "Drives path-traced surface glow independently of base Color (for example, Creases or Cavity for glowing cracks on dark rock)."
                )
                if material.emissionDriver.isEnabled || state.filtersInspector {
                    row("Glow color", help: "Color emitted where the Emission driver is active, independent of base surface color.") {
                        colourSwatch("Emission Driver Color", \.material.emissionDriverColour, range: Material.colourRange,
                                     help: "Color emitted where the Emission driver is active, independent of base surface color.")
                    }
                    .marked("material.emissionDriverColour")
                }
            }
            InspectorDisclosure(
                title: "Advanced",
                summary: SliderTravel.isModified(material.glitterSmoothing, from: Self.defaultScene.material.glitterSmoothing)
                    ? material.glitterSmoothing.formatted(.number.precision(.fractionLength(0...2))) : nil,
                animatedPaths: ["material.glitterSmoothing"],
                isExpanded: $showsFinishAdvanced,
                help: "Show or hide advanced shiny-surface controls (Glitter smoothing)."
            ) {
                numberRow("Glitter smoothing", \.material.glitterSmoothing, range: Material.amountRange, bar: .glitterSmoothing,
                          help: "Calms the sparkle of fine shiny detail, so the picture settles sooner. Higher: calmer, slightly darker and softer. Grayed out while nothing shines.")
                    .disabled(!material.withPlaneLists(orderedFor: state.scene.fractal.planes).hasShine(planeCount: state.scene.fractal.planes.count))
                    .marked("material.glitterSmoothing")
            }
        }
    }

    /// The fractal's Roughness and Metal, on the Finish rows and in a color's swatch alike.
    static let roughnessHelp = "1: matte, like chalk. Lower: shinier, with highlights and reflections; 0 is polished like a mirror."
    static let metalHelp = "0: stone, plastic or paint, with a colorless shine. 1: metal, whose reflections take the surface's color."

    /// The named materials (`MaterialPreset`): finishes, which keep the colors, then metals,
    /// which also set one plain color. Each is one undo step.
    private var materialPresetMenu: some View {
        Menu("More finishes…") {
            ForEach(MaterialPreset.finishes, id: \.name) { materialPresetButton($0) }
            Divider()
            ForEach(MaterialPreset.metals, id: \.name) { materialPresetButton($0) }
        }
        .fixedSize()
        .controlSize(.small)
    }

    private func materialChipButton(_ preset: MaterialPreset, isSelected: Bool) -> some View {
        Button { FileMenu.afterEditing { state.applyMaterialPreset(preset) } } label: {
            quickChipLabel(preset.chipName, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .help(preset.colour == nil
              ? "Apply the \(preset.name) finish (sets Roughness, Metal and Coat while keeping your colors)."
              : "Apply \(preset.name) (sets metallic shine and paints the shape in plain \(preset.name.lowercased())).")
        .accessibilityLabel(preset.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func materialPresetButton(_ preset: MaterialPreset) -> some View {
        Button(preset.name) {
            FileMenu.afterEditing { state.applyMaterialPreset(preset) }
        }
    }

    @ViewBuilder
    private func materialDriverRows(
        label: String,
        key: String,
        keyPath: WritableKeyPath<SceneModel, MaterialDriver>,
        valueRange: ClosedRange<Double>,
        valueBar: SliderTravel,
        driverHelp: String
    ) -> some View {
        let driver = state.scene[keyPath: keyPath]
        row(label, help: driverHelp) {
            // Choosing a source ends a fade a kept blend left part-way (`MaterialDriver.amount`).
            Picker(label, selection: Binding(get: { state.scene[keyPath: keyPath].source },
                                             set: { source in
                state.change(keyPath, actionName: "Change \(label) Driver") {
                    $0.source = source
                    $0.amount = 1
                }
            })) {
                Text("Off").tag(Material.GradientSource?.none)
                Divider()
                ForEach(Material.GradientSource.allCases, id: \.self) { source in
                    Text(source.name).tag(Material.GradientSource?.some(source))
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .controlSize(.small)
        }
        .marked("material.\(key).source")
        if driver.isEnabled || state.filtersInspector {
            numberRow("Min", keyPath.appending(path: \.rangeMin), range: Material.gradientBoundRange,
                      bar: .gradientBound, actionName: "Change \(label) Driver Min",
                      help: "Driver value mapped to Low (set Max below Min to invert).")
                .marked("material.\(key).rangeMin")
            numberRow("Max", keyPath.appending(path: \.rangeMax), range: Material.gradientBoundRange,
                      bar: .gradientBound, actionName: "Change \(label) Driver Max",
                      help: "Driver value mapped to High (set Max below Min to invert).")
                .marked("material.\(key).rangeMax")
            numberRow("Low", keyPath.appending(path: \.low), range: valueRange, bar: valueBar,
                      actionName: "Change \(label) Driver Low",
                      help: "\(label) value where the driver sits at or below Min.")
                .marked("material.\(key).low")
            numberRow("High", keyPath.appending(path: \.high), range: valueRange, bar: valueBar,
                      actionName: "Change \(label) Driver High",
                      help: "\(label) value where the driver sits at or above Max.")
                .marked("material.\(key).high")
        }
    }
}
