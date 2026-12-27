import SwiftUI

/// The Surface tab's Material Mask and Emission sections.
///
/// The Material Mask (step 70e-1; the Surface review, UI-033) gives the surface a second, accent
/// finish inside a band of a pattern (Curvature, Cavity…): Position, Band width and Feather
/// place the band, and the accent has its own Roughness, Metal, Coat, Micro-bump and Tint. It
/// replaced the Material Drivers section. A `MaterialDriver` still varies one value by a
/// pattern and range of its own, apart from the mask: the three are under Own Pattern, where
/// Min and Max say where along the pattern the change happens, Low and High what the value is
/// at each end. Emission's driver stays a section of its own.
extension Inspector {
    // MARK: Material Mask

    var materialMaskSection: some View {
        let material = state.scene.material
        let mask = material.mask
        let shows = mask.isEnabled || state.filtersInspector
        return InspectorSection(title: "Material Mask", isExpanded: $showsMaterialMask, reset: {
            state.change(\.material, actionName: "Reset Material Mask") { $0 = $0.withDefaultMaterialMask() }
            showMask(false)
        }, status: InspectorStatus.materialMask(material),
                                marks: ["material.mask", "material.roughnessDriver", "material.metalDriver",
                                        "material.coatDriver"]) {
            ScrubFieldRow(marks: ["material.mask.source"]) {
                maskSourceTile
                // Also while the view is on without a mask (an Undo, a material or a palette took
                // the mask away): all black, and this is the way back to the picture.
                if (mask.isEnabled || state.viewport.debugView == .mask) && !state.filtersInspector {
                    checkbox("Show mask", isOn: state.viewport.debugView == .mask, help: Self.showMaskHelp,
                             set: showMask)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if shows {
                groupRows(marks: ["material.mask.position", "material.mask.width", "material.mask.feather"]) {
                    groupHeading("Band", marks: ["material.mask.position", "material.mask.width", "material.mask.feather"]) {
                        if mask.isEnabled && !state.filtersInspector { maskEyedropperButton }
                    }
                    // The bar shows the picture's own values: nothing to show for a mask that is off.
                    if mask.isEnabled && !state.filtersInspector {
                        MaskBandBarView(state: state)
                    }
                    ScrubFieldRow(marks: ["material.mask.position", "material.mask.width", "material.mask.feather"]) {
                        maskTile("Position", mark: "material.mask.position", \.material.mask.position,
                                 range: MaterialMask.positionRange, bar: .maskPosition,
                                 help: "The middle of the band, as a value of the source pattern. Near 0 or 1 the band picks out that end of the pattern.")
                        maskTile("Band width", mark: "material.mask.width", \.material.mask.width,
                                 range: MaterialMask.widthRange, bar: .maskWidth,
                                 help: "How much of the pattern the band covers, from edge to edge.")
                        maskTile("Feather", mark: "material.mask.feather", \.material.mask.feather,
                                 range: MaterialMask.featherRange, bar: .maskFeather,
                                 help: "How far in from each edge the accent fades up to full strength. 0: sharp edges. More than half the Band width never reaches full strength.")
                    }
                }
                groupRows(marks: ["material.mask.roughness", "material.mask.metal", "material.mask.coat",
                                  "material.mask.bump", "material.mask.tintAmount", "material.mask.tint"]) {
                    groupHeading("Accent", marks: ["material.mask.roughness", "material.mask.metal", "material.mask.coat",
                                                   "material.mask.bump", "material.mask.tintAmount", "material.mask.tint"])
                    ScrubFieldRow(marks: ["material.mask.roughness", "material.mask.metal", "material.mask.coat"]) {
                        maskTile("Roughness", mark: "material.mask.roughness", \.material.mask.roughness,
                                 range: Material.amountRange, bar: .roughness,
                                 help: "Roughness inside the band; Finish sets it everywhere else. Grayed out while Roughness has a pattern of its own.")
                            .disabled(material.roughnessDriver.isEnabled && dimsInertControls)
                        maskTile("Metal", mark: "material.mask.metal", \.material.mask.metal,
                                 range: Material.amountRange, bar: .metal,
                                 help: "Metal inside the band; Finish sets it everywhere else. Grayed out while Metal has a pattern of its own.")
                            .disabled(material.metalDriver.isEnabled && dimsInertControls)
                        maskTile("Coat", mark: "material.mask.coat", \.material.mask.coat,
                                 range: Material.amountRange, bar: .coat,
                                 help: "Clear coat inside the band; Finish sets it everywhere else. Grayed out while Coat has a pattern of its own.")
                            .disabled(material.coatDriver.isEnabled && dimsInertControls)
                    }
                    ScrubFieldRow(marks: ["material.mask.bump", "material.mask.tintAmount", "material.mask.tint"]) {
                        maskTile("Micro-bump", mark: "material.mask.bump", \.material.mask.bump,
                                 range: Material.bumpRange, bar: .bump,
                                 help: "Micro-bump amount inside the band, so a polished vein can be smooth in grainy stone. Texture sets the pattern and size for both.")
                        maskTile("Tint", mark: "material.mask.tintAmount", \.material.mask.tintAmount,
                                 range: Material.amountRange, bar: .maskTintAmount,
                                 help: "How much of the Tint color replaces the surface's own colors inside the band. 0: the band keeps your palette.")
                        controlTile("Tint color", help: Self.maskTintHelp) {
                            colourSwatch("Mask Tint", \.material.mask.tint, range: Material.colourRange,
                                         help: Self.maskTintHelp)
                        }
                        .disabled(mask.tintAmount <= 0 && dimsInertControls)
                        .marked("material.mask.tint")
                    }
                }
            }
            ownPatterns
        }
    }

    /// The switch for the band bar's eyedropper: the icon alone, as under the gradient ramp.
    private var maskEyedropperButton: some View {
        ControlButton("Mask eyedropper", isOn: state.viewport.maskEyedropperIsOn, action: {
            FileMenu.afterEditing { state.viewport.maskEyedropperIsOn.toggle() }
        }) {
            Image(systemName: "eyedropper")
                .foregroundStyle(state.viewport.maskEyedropperIsOn ? Color.accentColor : Color.primary)
                .accessibilityLabel("Mask eyedropper")
        }
        .controlSize(.small)
        .help("Eyedropper: pick on the fractal. While on, the pointer over the picture shows on the bar which value of the pattern is under it. Click to center the band there: every point with a like value joins it. Drags still move the camera. Press Escape or click again to switch off.")
    }

    private static let showMaskHelp = "Shows where the mask lands instead of the picture: the base finish black, the accent white, the feather gray. Only a view: never saved with a scene or in a render."
    private static let maskTintHelp = "The accent's own color, mixed in by Tint: gold for a gilded vein."

    /// The picture, or the Material Mask view in its place (View → Material Mask is the same).
    private func showMask(_ on: Bool) {
        if on {
            state.viewport.debugView = .mask
        } else if state.viewport.debugView == .mask {
            state.viewport.debugView = .shaded
        }
    }

    /// The menu that switches the mask on by choosing the pattern its band selects along.
    private var maskSourceTile: some View {
        let help = "The pattern the band selects along; Off for no mask. The Color tab's gradient keeps a source of its own."
        let current = state.scene.material.mask.source?.name ?? "Off"
        func pick(_ source: Material.GradientSource?) -> ControlMenu.Item {
            .option(ControlOption(title: source?.name ?? "Off") {
                FileMenu.afterEditing {
                    state.set(\.material.mask.source, to: source, actionName: "Change Mask Source")
                    // With no mask the view would be all black.
                    if source == nil { showMask(false) }
                }
            })
        }
        return controlTile("Source", help: help) {
            ControlMenu(name: "Mask source", title: current, current: current,
                        items: [pick(nil), .divider] + Material.GradientSource.allCases.map(pick))
        }
        .marked("material.mask.source")
    }

    /// One of the mask's numbers, named for undo by the mask ("Change Mask Roughness": Finish
    /// has a Roughness too). `mark` is its `SettingName` path, written out at each call for
    /// `InspectorMarkTests`.
    private func maskTile(_ label: String, mark: String, _ keyPath: WritableKeyPath<SceneModel, Double>,
                          range: ClosedRange<Double>, bar: SliderTravel, help: String) -> some View {
        scrubField(label, keyPath, range: range, bar: bar,
                   actionName: "Change Mask \(label)", resetName: "Reset Mask \(label)", help: help)
            .marked(mark)
    }

    // MARK: Own Pattern

    /// Roughness, Metal and Coat, each able to leave the mask for a pattern and range of its
    /// own (owner, 2026-12-26): what the Material Drivers section held, and how a scene saved
    /// with drivers that disagree still opens as it looked.
    private var ownPatterns: some View {
        let material = state.scene.material
        let on = [(material.roughnessDriver, "Roughness"), (material.metalDriver, "Metal"),
                  (material.coatDriver, "Coat")].filter(\.0.isEnabled).map(\.1)
        return InspectorDisclosure(
            title: "Own Pattern",
            summary: on.isEmpty ? "None" : on.joined(separator: " · "),
            animatedPaths: ["material.roughnessDriver", "material.metalDriver", "material.coatDriver"],
            isExpanded: $showsOwnPatterns,
            help: "Give Roughness, Metal or Coat a pattern and range of its own. That value then follows its pattern everywhere and ignores the mask and its Finish tile."
        ) {
            materialDriverRows("Roughness", key: "roughnessDriver", \.material.roughnessDriver,
                               valueRange: Material.amountRange, valueBar: .roughness,
                               help: "Roughness by a pattern of its own (for example, Curvature for polished worn edges on matte stone). Off: Finish and the mask set it.")
            materialDriverRows("Metal", key: "metalDriver", \.material.metalDriver,
                               valueRange: Material.amountRange, valueBar: .metal,
                               help: "Metal by a pattern of its own (for example, Creases or Cavity for metallic veins and dust). Off: Finish and the mask set it.")
            materialDriverRows("Coat", key: "coatDriver", \.material.coatDriver,
                               valueRange: Material.amountRange, valueBar: .coat,
                               help: "Clear coat by a pattern of its own (for example, Cavity or Strata for wet glazed hollows). Off: Finish and the mask set it.")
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
        let group = "Material Mask/\(label)"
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
