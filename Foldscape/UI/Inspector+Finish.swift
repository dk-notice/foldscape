import SwiftUI

/// The Surface tab's Finish section (step 34a split it from the colors): how the surface
/// reflects. The Material menu (`MaterialPreset`), Roughness and Metal for the whole surface or
/// per color (each color's own is in its swatch, `Inspector+Colour.swift`), Glitter smoothing
/// and the clear coat. Every change goes through `AppState.set`, so it can be undone.
extension Inspector {
    var finishSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Finish", isExpanded: $showsFinish, reset: {
            state.set(\.material, to: state.scene.material.withDefaultFinish(), actionName: "Reset Finish")
        }, status: InspectorStatus.finish(material),
                                marks: ["material.finishPerColour", "material.roughness", "material.metal", "material.glitterSmoothing",
                   "material.coat", "material.coatRoughness"]) {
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
                state.set(\.material, to: state.scene.material.withFinishPerColour(on),
                          actionName: on ? "Roughness and Metal per Color" : "One Roughness and Metal")
            }
            .marked("material.finishPerColour")
            // With a finish per color, these two set only the banding's, and are greyed out
            // when no banding shows.
            let perColourHelp = material.finishPerColour ? " Per color on: only the banding's." : ""
            numberRow("Roughness", \.material.roughness, range: Material.amountRange, bar: .roughness,
                      help: Self.roughnessHelp + perColourHelp)
                .disabled(!material.surfaceFinishShows)
                .marked("material.roughness")
            numberRow("Metal", \.material.metal, range: Material.amountRange, bar: .metal,
                      help: Self.metalHelp + perColourHelp)
                .disabled(!material.surfaceFinishShows)
                .marked("material.metal")
            numberRow("Coat", \.material.coat, range: Material.amountRange, bar: .coat,
                      help: "A clear glossy layer over the surface, like lacquer or glaze; the color under it looks deeper. 0: none.")
                .marked("material.coat")
            numberRow("Coat roughness", \.material.coatRoughness, range: Material.amountRange, bar: .coatRoughness,
                      help: "How sharp the coat's reflections are: 0 is polished. The surface under it keeps its own Roughness. Grayed out while Coat is 0.")
                .disabled(material.coat <= 0)
                .marked("material.coatRoughness")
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
                    .disabled(!material.hasShine(planeCount: state.scene.fractal.planes.count))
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
        Button { FileMenu.afterEditing { applyMaterialPreset(preset) } } label: {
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
            FileMenu.afterEditing { applyMaterialPreset(preset) }
        }
    }

    private func applyMaterialPreset(_ preset: MaterialPreset) {
        state.pause()
        state.set(\.material, to: state.scene.material.applying(preset), actionName: "\(preset.name) Material")
    }
}
