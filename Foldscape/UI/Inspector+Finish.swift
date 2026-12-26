import SwiftUI

/// The Surface tab's Finish section (step 34a split it from the colors): how the surface
/// reflects. The Material menu (`MaterialPreset`), Roughness, Metal, Coat, decoupled Material
/// drivers, and Glitter smoothing. Every change goes through `AppState.set`, so it can be undone.
extension Inspector {
    var finishSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Finish", isExpanded: $showsFinish, reset: {
            state.change(\.material, actionName: "Reset Finish") { $0 = $0.withDefaultFinish() }
        }, status: InspectorStatus.finish(material),
                                marks: ["material.roughness", "material.metal", "material.glitterSmoothing",
                   "material.coat", "material.coatRoughness",
                   "material.bump", "material.bumpSize", "material.bumpPattern",
                   "material.sheen", "material.sheenRoughness", "material.sheenColour",
                   "material.translucency", "material.translucencyDepth", "material.translucencyColour",
                   "material.transmission", "material.ior", "material.absorptionDepth",
                   "material.subsurface", "material.subsurfaceDepth", "material.subsurfaceColour",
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
            numberRow("Roughness", \.material.roughness, range: Material.amountRange, bar: .roughness,
                      help: Self.roughnessHelp)
                .disabled(material.roughnessDriver.isEnabled && dimsInertControls)
                .marked("material.roughness")
            numberRow("Metal", \.material.metal, range: Material.amountRange, bar: .metal,
                      help: Self.metalHelp)
                .disabled(material.metalDriver.isEnabled && dimsInertControls)
                .marked("material.metal")
            numberRow("Coat", \.material.coat, range: Material.amountRange, bar: .coat,
                      help: "A clear glossy layer over the surface, like lacquer or glaze; the color under it looks deeper. 0: none.")
                .disabled(material.coatDriver.isEnabled && dimsInertControls)
                .marked("material.coat")
            numberRow("Coat roughness", \.material.coatRoughness, range: Material.amountRange, bar: .coatRoughness,
                      help: "How sharp the coat's reflections are: 0 is polished. The surface under it keeps its own Roughness. Grayed out while nothing has a coat.")
                .disabled(!material.coatRoughnessShows && dimsInertControls)
                .marked("material.coatRoughness")
            numberRow("Micro-bump", \.material.bump, range: Material.amountRange, bar: .bump,
                      actionName: "Change Micro-Bump",
                      help: "Procedural micro-surface texture that tilts the shading normal without changing geometry: stone grain, coral pores, carved strata, or orbit grooves. 0: off.")
                .marked("material.bump")
            if material.bump > 0 || state.filtersInspector {
                numberRow("Bump size", \.material.bumpSize, range: Material.bumpSizeRange, bar: .bumpSize,
                          actionName: "Change Bump Size",
                          help: "Size of the micro-surface features in fractal space. Smaller is finer grain; larger is broader carved texture.")
                    .marked("material.bumpSize")
                row("Bump pattern", help: "Grain for stone and sandstone, Pores for coral and bone, Strata for carved layers, or Grooves following the fractal's orbit.") {
                    ControlPicker("Bump pattern", selection: sceneValue(\.material.bumpPattern, actionName: "Change Bump Pattern"),
                                  items: Material.BumpPattern.allCases.map { .init(title: $0.name, value: $0) })
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .controlSize(.small)
                }
                .marked("material.bumpPattern")
            }
            numberRow("Sheen", \.material.sheen, range: Material.amountRange, bar: .sheen,
                      actionName: "Change Sheen",
                      help: "Soft grazing-angle velvet or powdery mineral sheen that brightens silhouettes without adding extra energy. 0: off.")
                .marked("material.sheen")
            if material.sheen > 0 || state.filtersInspector {
                numberRow("Sheen roughness", \.material.sheenRoughness, range: Material.amountRange, bar: .sheenRoughness,
                          actionName: "Change Sheen Roughness",
                          help: "0: tight velvet rim right along silhouettes. 1: broad powdery mineral bloom across grazing faces.")
                    .marked("material.sheenRoughness")
                let sheenColourHelp = "Color of the velvet or mineral sheen layer."
                row("Sheen color", help: sheenColourHelp) {
                    colourSwatch("Sheen Color", \.material.sheenColour, range: Material.colourRange, help: sheenColourHelp)
                }
                .marked("material.sheenColour")
            }
            numberRow("Translucency", \.material.translucency, range: Material.amountRange, bar: .translucency,
                      actionName: "Change Translucency",
                      help: "Thin-edge backlighting through narrow coral fins, jade ridges, and wax edges when lit from behind. 0: off.")
                .marked("material.translucency")
            if material.translucency > 0 || state.filtersInspector {
                numberRow("Edge depth", \.material.translucencyDepth, range: Material.translucencyDepthRange,
                          bar: .translucencyDepth, actionName: "Change Translucency Depth",
                          help: "How thick an edge can be and still transmit backlight. Larger values let thicker walls glow.")
                    .marked("material.translucencyDepth")
                let translucencyColourHelp = "Subsurface color glowing through thin backlit edges."
                row("Backlight", help: translucencyColourHelp) {
                    colourSwatch("Translucency Color", \.material.translucencyColour, range: Material.colourRange,
                                 help: translucencyColourHelp)
                }
                .marked("material.translucencyColour")
            }
            numberRow("Transmission", \.material.transmission, range: Material.amountRange, bar: .transmission,
                      actionName: "Change Transmission",
                      help: "Refractive glass or crystal transmission through the solid (scaled down by Metal). 0: opaque; 1: clear or frosted glass depending on Roughness.")
                .marked("material.transmission")
            if material.transmission > 0 || state.filtersInspector {
                numberRow("IOR", \.material.ior, range: Material.iorRange, bar: .ior,
                          actionName: "Change IOR",
                          help: "Index of refraction controlling Snell bending and Fresnel reflections: 1.33 for water, 1.5 for glass, 1.77 for sapphire, 2.42 for diamond.")
                    .marked("material.ior")
                numberRow("Glass depth", \.material.absorptionDepth, range: Material.absorptionDepthRange,
                          bar: .absorptionDepth, actionName: "Change Glass Depth",
                          help: "Thickness in fractal units at which Beer–Lambert absorption reaches the surface color. Smaller deepens crystal tint; larger keeps glass clear.")
                    .marked("material.absorptionDepth")
            }
            numberRow("Subsurface", \.material.subsurface, range: Material.amountRange, bar: .subsurface,
                      actionName: "Change Subsurface",
                      help: "Multi-bounce volumetric subsurface scattering inside the solid for wax, marble, jade, or milky crystal. 0: off.")
                .marked("material.subsurface")
            if material.subsurface > 0 || state.filtersInspector {
                numberRow("Scatter depth", \.material.subsurfaceDepth, range: Material.subsurfaceDepthRange,
                          bar: .subsurfaceDepth, actionName: "Change Scatter Depth",
                          help: "Mean free path in fractal units that light travels between scatters inside the volume. Larger values glow deeper through thick ridges.")
                    .marked("material.subsurfaceDepth")
                let subsurfaceColourHelp = "Color of light scattered inside the volume during multi-bounce subsurface scattering."
                row("Scatter color", help: subsurfaceColourHelp) {
                    colourSwatch("Subsurface Color", \.material.subsurfaceColour, range: Material.colourRange,
                                 help: subsurfaceColourHelp)
                }
                .marked("material.subsurfaceColour")
            }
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
                    .disabled(!material.hasShine && dimsInertControls)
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
        ControlMenu(name: "More finishes…", title: "More finishes…",
                    items: MaterialPreset.finishes.map(materialPresetOption) + [.divider]
                        + MaterialPreset.metals.map(materialPresetOption))
        .fixedSize()
        .controlSize(.small)
    }

    private func materialChipButton(_ preset: MaterialPreset, isSelected: Bool) -> some View {
        ControlButton(preset.name, value: isSelected ? "selected" : nil,
                      action: { FileMenu.afterEditing { state.applyMaterialPreset(preset) } }) {
            quickChipLabel(preset.chipName, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .help(preset.colour == nil
              ? "Apply the \(preset.name) finish (sets Roughness, Metal and Coat while keeping your colors)."
              : "Apply \(preset.name) (sets metallic shine and paints the shape in plain \(preset.name.lowercased())).")
        .accessibilityLabel(preset.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func materialPresetOption(_ preset: MaterialPreset) -> ControlMenu.Item {
        .option(ControlOption(title: preset.name) {
            FileMenu.afterEditing { state.applyMaterialPreset(preset) }
        })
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
            let sources = Material.GradientSource.allCases.enumerated().map { index, source in
                ControlPicker<Material.GradientSource?>.Item(title: source.name, value: source, startsGroup: index == 0)
            }
            ControlPicker("\(label) driver", selection: Binding(get: { state.scene[keyPath: keyPath].source },
                                                                set: { source in
                state.set(keyPath.appending(path: \.source), to: source, actionName: "Change \(label) Driver")
            }), items: [.init(title: "Off", value: nil)] + sources)
            .pickerStyle(.menu)
            .labelsHidden()
            .controlSize(.small)
        }
        .marked("material.\(key).source")
        if driver.isEnabled || state.filtersInspector {
            // Every driver has these four rows, so the control channel names them by driver.
            Group {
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
            .environment(\.controlSection, "Finish/\(label) driver")
        }
    }
}
