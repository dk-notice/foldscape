import SwiftUI

/// The Surface tab's Material Drivers and Emission sections (step 70-2a; one group of Finish
/// before it). A `MaterialDriver` varies one value across the surface by a structural signal
/// (Curvature, Cavity…) independent of the color: Min and Max say where along the signal the
/// change happens, Low and High what the value is at each end.
///
/// Material Drivers holds Roughness, Metal and Coat, kept compact: a Material Mask is planned
/// to replace these three (the Surface review, UI-033). Emission stays a section of its own.
extension Inspector {
    // MARK: Material Drivers

    var materialDriversSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Material Drivers", isExpanded: $showsMaterialDrivers, reset: {
            state.change(\.material, actionName: "Reset Material Drivers") { $0 = $0.withDefaultMaterialDrivers() }
        }, status: InspectorStatus.materialDrivers(material),
                                marks: ["material.roughnessDriver", "material.metalDriver", "material.coatDriver"]) {
            materialDriverRows("Roughness", key: "roughnessDriver", \.material.roughnessDriver,
                               valueRange: Material.amountRange, valueBar: .roughness,
                               help: "Drives surface Roughness independently of base Color (for example, Curvature for polished worn edges on matte stone).")
            materialDriverRows("Metal", key: "metalDriver", \.material.metalDriver,
                               valueRange: Material.amountRange, valueBar: .metal,
                               help: "Drives metallic sheen independently of base Color (for example, Creases or Cavity for metallic veins and dust).")
            materialDriverRows("Coat", key: "coatDriver", \.material.coatDriver,
                               valueRange: Material.amountRange, valueBar: .coat,
                               help: "Drives clear-coat thickness independently of base Color (for example, Cavity or Strata for wet glazed hollows).")
        }
    }

    /// One driver: its source, with Min and Max beside it and Low and High beneath while it is on.
    @ViewBuilder
    private func materialDriverRows(_ label: String, key: String,
                                    _ keyPath: WritableKeyPath<SceneModel, MaterialDriver>,
                                    valueRange: ClosedRange<Double>, valueBar: SliderTravel,
                                    help: String) -> some View {
        let driver = state.scene[keyPath: keyPath]
        let shows = driver.isEnabled || state.filtersInspector
        // Every driver has these four tiles, so the control channel names them by driver.
        let group = "Material Drivers/\(label)"
        groupRows(marks: ["material.\(key).source", "material.\(key).rangeMin", "material.\(key).rangeMax",
                          "material.\(key).low", "material.\(key).high"]) {
            ScrubFieldRow(marks: ["material.\(key).source", "material.\(key).rangeMin", "material.\(key).rangeMax"]) {
                driverSourceTile(label, name: "\(label) driver", key: key, keyPath, help: help)
                if shows {
                    driverTile("Min", of: label, mark: "material.\(key).rangeMin", keyPath.appending(path: \.rangeMin),
                               range: Material.gradientBoundRange, bar: .gradientBound,
                               help: "Driver value mapped to Low (set Max below Min to invert).")
                        .environment(\.controlSection, group)
                    driverTile("Max", of: label, mark: "material.\(key).rangeMax", keyPath.appending(path: \.rangeMax),
                               range: Material.gradientBoundRange, bar: .gradientBound,
                               help: "Driver value mapped to High (set Max below Min to invert).")
                        .environment(\.controlSection, group)
                }
            }
            if shows {
                ScrubFieldRow(marks: ["material.\(key).low", "material.\(key).high"]) {
                    driverTile("Low", of: label, mark: "material.\(key).low", keyPath.appending(path: \.low),
                               range: valueRange, bar: valueBar,
                               help: "\(label) value where the driver sits at or below Min.")
                    driverTile("High", of: label, mark: "material.\(key).high", keyPath.appending(path: \.high),
                               range: valueRange, bar: valueBar,
                               help: "\(label) value where the driver sits at or above Max.")
                }
                .environment(\.controlSection, group)
            }
        }
    }

    // MARK: Emission

    var emissionSection: some View {
        let material = state.scene.material
        let driver = material.emissionDriver
        let isMuted = state.scene.lighting.emissiveMultiplier <= 0
        return InspectorSection(title: "Emission", isExpanded: $showsEmission, reset: {
            state.change(\.material, actionName: "Reset Emission") { $0 = $0.withDefaultEmission() }
        }, status: InspectorStatus.emission(material, emissiveMultiplier: state.scene.lighting.emissiveMultiplier),
                                marks: ["material.emissionDriver", "material.emissionDriverColour"]) {
            // What the multiplier at 0 does is invisible from here: every glow is simply gone.
            if isMuted, driver.isEnabled {
                tileNote("Muted: nothing glows while Light → Sky → Emissive multiplier is 0.")
            }
            ScrubFieldRow(marks: ["material.emissionDriver.source", "material.emissionDriverColour"]) {
                driverSourceTile("Source", name: "Emission driver", key: "emissionDriver", \.material.emissionDriver,
                                 help: "Drives path-traced surface glow independently of base Color (for example, Creases or Cavity for glowing cracks on dark rock). A gradient color's own glow is on the Color tab, and the two add.")
                controlTile("Glow color", help: Self.glowColourHelp) {
                    colourSwatch("Glow Color", \.material.emissionDriverColour, range: Material.colourRange,
                                 help: Self.glowColourHelp)
                }
                .disabled(!driver.isEnabled && dimsInertControls)
                .marked("material.emissionDriverColour")
            }
            if driver.isEnabled || state.filtersInspector {
                groupRows(marks: ["material.emissionDriver.rangeMin", "material.emissionDriver.rangeMax"]) {
                    groupHeading("Where", marks: ["material.emissionDriver.rangeMin", "material.emissionDriver.rangeMax"])
                    ScrubFieldRow(marks: ["material.emissionDriver.rangeMin", "material.emissionDriver.rangeMax"]) {
                        driverTile("Min", of: "Emission", mark: "material.emissionDriver.rangeMin",
                                   \.material.emissionDriver.rangeMin, range: Material.gradientBoundRange, bar: .gradientBound,
                                   help: "Where along the source the glow starts to change from Low to High (set Max below Min to invert).")
                        driverTile("Max", of: "Emission", mark: "material.emissionDriver.rangeMax",
                                   \.material.emissionDriver.rangeMax, range: Material.gradientBoundRange, bar: .gradientBound,
                                   help: "Where along the source the glow reaches High (set Max below Min to invert).")
                    }
                }
                groupRows(marks: ["material.emissionDriver.low", "material.emissionDriver.high"]) {
                    groupHeading("Brightness", marks: ["material.emissionDriver.low", "material.emissionDriver.high"])
                    ScrubFieldRow(marks: ["material.emissionDriver.low", "material.emissionDriver.high"]) {
                        driverTile("Low", of: "Emission", mark: "material.emissionDriver.low",
                                   \.material.emissionDriver.low, range: Material.emissionRange, bar: .emissionDriver,
                                   help: "How much light the surface gives off where the source sits at or below Min.")
                        driverTile("High", of: "Emission", mark: "material.emissionDriver.high",
                                   \.material.emissionDriver.high, range: Material.emissionRange, bar: .emissionDriver,
                                   help: "How much light the surface gives off where the source sits at or above Max.")
                    }
                }
            }
        }
    }

    private static let glowColourHelp = "Color emitted where the Emission driver is active, independent of base surface color."

    // MARK: A driver's tiles

    /// The menu that switches a driver on by choosing its source. `label` is what the tile
    /// says; `name` is what the control channel calls it.
    private func driverSourceTile(_ label: String, name: String, key: String,
                                  _ keyPath: WritableKeyPath<SceneModel, MaterialDriver>,
                                  help: String) -> some View {
        let current = state.scene[keyPath: keyPath].source?.name ?? "Off"
        func pick(_ source: Material.GradientSource?) -> ControlMenu.Item {
            .option(ControlOption(title: source?.name ?? "Off") {
                FileMenu.afterEditing {
                    state.set(keyPath.appending(path: \.source), to: source, actionName: "Change \(name.capitalized)")
                }
            })
        }
        return controlTile(label, help: help) {
            ControlMenu(name: name, title: current, current: current,
                        items: [pick(nil), .divider] + Material.GradientSource.allCases.map(pick))
        }
        .marked("material.\(key).source")
    }

    /// One of a driver's four numbers, named for undo by its driver ("Change Metal Driver Low").
    /// `mark` is its `SettingName` path, written out at each call for `InspectorMarkTests`.
    private func driverTile(_ label: String, of driver: String, mark: String,
                            _ keyPath: WritableKeyPath<SceneModel, Double>,
                            range: ClosedRange<Double>, bar: SliderTravel, help: String) -> some View {
        scrubField(label, keyPath, range: range, bar: bar,
                   actionName: "Change \(driver) Driver \(label)", resetName: "Reset \(driver) Driver \(label)",
                   help: help)
            .marked(mark)
    }
}
