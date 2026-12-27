import SwiftUI

/// The Surface tab's Material and Finish sections (step 70-2a, the Surface review's UI-030 and
/// UI-032): choosing a named material (`MaterialPreset`), then refining how the surface
/// reflects: Roughness, Metal, Coat, Sheen and Glitter smoothing, on number tiles. Texture, Light
/// Through, Material Drivers and Emission were Finish rows until this step and have their own
/// files. Every change goes through `AppState.set`, so it can be undone.
extension Inspector {
    // MARK: Material

    /// A browser, like the Palette Library: a material writes values across Finish and Light
    /// Through and the scene stores those values, not a choice, so there is nothing for a Reset
    /// to clear (Undo reverses a pick). It has no settings of its own, so no marks, and it goes
    /// with "only animated" on.
    var surfaceMaterialSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Material", isExpanded: $showsSurfaceMaterial,
                                status: InspectorStatus.material(material)) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    ForEach(MaterialPreset.buttons.prefix(3), id: \.name) { materialButton($0, material) }
                }
                HStack(spacing: 4) {
                    ForEach(MaterialPreset.buttons.dropFirst(3), id: \.name) { materialButton($0, material) }
                }
                HStack(spacing: 4) {
                    Text("Glass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 4)
                    ForEach(MaterialPreset.glasses, id: \.name) { materialButton($0, material) }
                }
                // Until Finish Only (step 70c) separates a metal's color from its finish, these
                // three still replace the palette, so they sit apart from the seven.
                ControlMenu(name: "Metal colors", title: "Metal Colors",
                            items: MaterialPreset.metals.map { preset in
                                .option(ControlOption(title: preset.name) {
                                    FileMenu.afterEditing { state.applyMaterialPreset(preset) }
                                })
                            })
                .fixedSize()
                .controlSize(.small)
                .help("Gold, Copper or Brushed Steel: a metal finish that also replaces your palette with that one plain color.")
            }
        }
    }

    private func materialButton(_ preset: MaterialPreset, _ material: Material) -> some View {
        let isSelected = material.matches(preset)
        // "Metal" and "Glass" alone are Finish's and Light Through's numbers, which scripts set
        // by those names (`ControlRegisterViewTests` holds every button's name apart).
        let controlName = preset == .metal || preset == .glass ? "\(preset.name) material" : preset.name
        return ControlButton(controlName, value: isSelected ? "selected" : nil,
                             action: { FileMenu.afterEditing { state.applyMaterialPreset(preset) } }) {
            quickChipLabel(preset.buttonName, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .help("Apply \(preset.name): sets the finish and what light passes through, and switches the material drivers off. Keeps your colors and texture.")
        .accessibilityLabel(preset.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Finish

    var finishSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Finish", isExpanded: $showsFinish, reset: {
            state.change(\.material, actionName: "Reset Finish") { $0 = $0.withDefaultFinish() }
        }, status: InspectorStatus.finish(material),
                                marks: ["material.roughness", "material.metal", "material.coat",
                                        "material.coatRoughness", "material.sheen", "material.sheenRoughness",
                                        "material.sheenColour", "material.glitterSmoothing"]) {
            ScrubFieldRow(marks: ["material.roughness", "material.metal", "material.coat"]) {
                scrubField("Roughness", \.material.roughness, range: Material.amountRange, bar: .roughness,
                           help: Self.roughnessHelp)
                    .disabled(material.roughnessDriver.isEnabled && dimsInertControls)
                    .marked("material.roughness")
                scrubField("Metal", \.material.metal, range: Material.amountRange, bar: .metal,
                           help: Self.metalHelp)
                    .disabled(material.metalDriver.isEnabled && dimsInertControls)
                    .marked("material.metal")
                scrubField("Coat", \.material.coat, range: Material.amountRange, bar: .coat,
                           help: "A clear glossy layer over the surface, like lacquer or glaze; the color under it looks deeper. 0: none.")
                    .disabled(material.coatDriver.isEnabled && dimsInertControls)
                    .marked("material.coat")
            }
            // Both stay in place whatever their values, so the row doesn't jump.
            ScrubFieldRow(marks: ["material.coatRoughness", "material.sheen"]) {
                scrubField("Coat roughness", \.material.coatRoughness, range: Material.amountRange, bar: .coatRoughness,
                           help: "How sharp the coat's reflections are: 0 is polished. The surface under it keeps its own Roughness. Grayed out while nothing has a coat.")
                    .disabled(!material.coatRoughnessShows && dimsInertControls)
                    .marked("material.coatRoughness")
                scrubField("Sheen", \.material.sheen, range: Material.amountRange, bar: .sheen,
                           help: "Soft grazing-angle velvet or powdery mineral sheen that brightens silhouettes without adding extra energy. 0: off.")
                    .marked("material.sheen")
            }
            if material.sheen > 0 || state.filtersInspector {
                ScrubFieldRow(marks: ["material.sheenRoughness", "material.sheenColour"]) {
                    // The saved value is the sheen's roughness; "width" says what it does to the rim.
                    scrubField("Sheen width", \.material.sheenRoughness, range: Material.amountRange, bar: .sheenRoughness,
                               help: "0: tight velvet rim right along silhouettes. 1: broad powdery mineral bloom across grazing faces.")
                        .marked("material.sheenRoughness")
                    controlTile("Sheen color", help: Self.sheenColourHelp) {
                        colourSwatch("Sheen Color", \.material.sheenColour, range: Material.colourRange,
                                     help: Self.sheenColourHelp)
                    }
                    .marked("material.sheenColour")
                }
            }
            ScrubFieldRow(marks: ["material.glitterSmoothing"]) {
                scrubField("Glitter smoothing", \.material.glitterSmoothing, range: Material.amountRange,
                           bar: .glitterSmoothing,
                           help: "Calms the sparkle of fine shiny detail, so the picture settles sooner. Higher: calmer, slightly darker and softer. Grayed out while nothing shines.")
                    .disabled(!material.hasShine && dimsInertControls)
                    .marked("material.glitterSmoothing")
            }
        }
    }

    /// The fractal's Roughness and Metal, on the Finish tiles and in a color's swatch alike.
    static let roughnessHelp = "1: matte, like chalk. Lower: shinier, with highlights and reflections; 0 is polished like a mirror."
    static let metalHelp = "0: stone, plastic or paint, with a colorless shine. 1: metal, whose reflections take the surface's color."
    private static let sheenColourHelp = "Color of the velvet or mineral sheen layer."
}
