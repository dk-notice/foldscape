import SwiftUI

/// The Light Stack (step 71b-2a; `L21` of the lighting ideas): every source of light in one
/// compact list at the top of Lights, a row each for the sun, the extra lights, the headlight,
/// the sky and glowing surfaces: On (the sky's and the glow's since step 71b-2b), Solo, a dot
/// in its color, its name, its brightness. A
/// click on a light's name shows that light's settings below (the picker's job until then);
/// Sky and Emissive open their own sections, which keep their rows, since a section belongs
/// to one timeline track. Balancing the lights against each other needs them side by side.
extension Inspector {
    var lightStack: some View {
        let lighting = state.scene.lighting
        let headlights = lighting.choices.filter { lighting.light($0)?.kind == .headlight }
        // The headlight last among the lights, as in the picker before: it is the camera's own.
        let lights = lighting.choices.filter { !headlights.contains($0) } + headlights
        // With "only animated" on, a row stays only while something of its own changes in the
        // clip: any value of a light (its row is also the way to its settings below), the
        // sky's or the glow's switch or brightness. The buttons that add and remove go
        // (recommended, owner OK'd, 2026-12-31; until then every row stayed, without its switch).
        let filters = state.filtersInspector
        return VStack(spacing: 2) {
            ForEach(lights, id: \.self) { choice in
                if let light = lighting.light(choice) {
                    lightStackRow(choice, light).shownWhenAnimated(choice.settingPaths)
                }
            }
            if headlights.isEmpty && state.canAddLight && !filters { newHeadlightRow }
            skyStackRow.shownWhenAnimated(["skyIsOn", "skyBrightness"])
            emissiveStackRow.shownWhenAnimated(["emissiveIsOn", "emissiveMultiplier"])
            if !filters { lightCountButtons }
        }
    }

    // MARK: The rows

    private func lightStackRow(_ choice: LightChoice, _ light: Light) -> some View {
        let lighting = state.scene.lighting
        let actionName = "Change \(choice.name) Brightness"
        let fallback = defaultLight(for: choice).brightness
        let isSelected = state.shownLight == choice
        return stackRow(controlName: choice.name, isSelected: isSelected, solo: .light(choice),
                        help: lighting.describe(choice, seenFrom: state.activeViewportCamera)
                            + (light.isOn ? "" : " (off)") + ". Click to show this light's settings below.") {
            checkbox("\(choice.name) On", isOn: light.isOn,
                     help: "Switch this light off to see the picture without it. Its settings are kept, and saved with the scene.") {
                state.switchLight(choice, on: $0)
            }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .marked(lightMark(choice, "sunIsOn", "lights[#].isOn"))
        } name: {
            ControlButton("Show \(choice.name)", value: isSelected ? "selected" : nil, action: {
                FileMenu.afterEditing { state.viewport.selectedLight = choice }
            }) {
                stackName(lighting.name(of: .light(choice)), isDimmed: !light.isOn) {
                    LightStackDot(colour: light.colour, isLit: light.effectiveBrightness > 0,
                                  isHeadlight: light.kind == .headlight)
                }
            }
        } level: {
            // The same number as the Brightness tile below, without its name: the row has it.
            ScrubField(label: "\(choice.name) Brightness",
                       value: lightValue(choice, \.brightness, actionName: actionName),
                       travel: light.kind == .headlight ? .headlightBrightness : .lightBrightness,
                       help: "How strong this light is: scrub to balance it against the others. \(Stops.text(light.brightness)) from brightness 1.",
                       defaultValue: fallback,
                       onReset: {
                           state.change(\.lighting, actionName: "Reset \(choice.name) Brightness") {
                               $0.changeLight(choice) { $0.brightness = fallback }
                           }
                       },
                       onDrag: drag(actionName), showsLabel: false)
        }
    }

    /// The headlight's place while the scene has none: a click anywhere on the row adds one,
    /// switched on, as the picker's torch did (step 71b-1). The empty box stands where the
    /// other rows have their switch.
    private var newHeadlightRow: some View {
        ControlButton("Headlight On", isOn: false, action: { FileMenu.afterEditing { state.switchHeadlight(on: true) } }) {
            HStack(spacing: 5) {
                Image(systemName: "square").foregroundStyle(.secondary).frame(width: 16)
                Color.clear.frame(width: 18, height: 16)
                stackName("Headlight", isDimmed: true) {
                    LightStackDot(colour: .zero, isLit: false, isHeadlight: true)
                }
            }
        }
        .buttonStyle(.plain)
        .help("Switch the headlight on: a gentle light at the camera that reaches crevices and insides.")
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
    }

    private var skyStackRow: some View {
        let lighting = state.scene.lighting
        return stackRow(controlName: "Sky Light", isSelected: false, solo: .sky,
                        help: "The light the sky gives, filling the shadows" + (lighting.skyIsOn ? "" : " (off)") + ". Click to open Sky Light, below.") {
            checkbox("Sky On", isOn: lighting.skyIsOn,
                     help: "Switch the sky off to see the picture without its light. Where the sky is the backdrop too, that goes black; a separate backdrop (World) stays. Its settings are kept, and saved with the scene.") {
                state.switchSky(on: $0)
            }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .marked("skyIsOn")
        } name: {
            ControlButton("Show Sky Light", action: { FileMenu.afterEditing { showsSky = true } }) {
                stackName("Sky", isDimmed: lighting.effectiveSkyBrightness <= 0) {
                    Circle().fill(LinearGradient(colors: [LightStackDot.colour(lighting.skyZenith),
                                                          LightStackDot.colour(lighting.skyHorizon)],
                                                 startPoint: .top, endPoint: .bottom))
                        .strokeBorder(.black.opacity(0.5), lineWidth: 1)
                }
            }
        } level: {
            stackLevel(scrubField("Sky Brightness", \.lighting.skyBrightness, range: Lighting.skyBrightnessRange,
                                  bar: .skyBrightness,
                                  help: "How bright the sky is: the same number as Sky Light's Brightness. \(Stops.text(lighting.skyBrightness)) from brightness 1."))
        }
    }

    private var emissiveStackRow: some View {
        let lighting = state.scene.lighting
        return stackRow(controlName: "Emissive", isSelected: false, solo: .emissive,
                        help: "The light glowing surfaces give (Surface → Emission, color stops, Cut Face)" + (lighting.emissiveIsOn ? "" : " (off)") + ". Click to open Global, below.") {
            checkbox("Emissive On", isOn: lighting.emissiveIsOn,
                     help: "Switch every glowing surface off to see the picture without their light. The multiplier is kept, and saved with the scene.") {
                state.switchEmissive(on: $0)
            }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .marked("emissiveIsOn")
        } name: {
            ControlButton("Show Emissive", action: { FileMenu.afterEditing { showsGlobalLight = true } }) {
                stackName("Emissive", isDimmed: lighting.effectiveEmissiveMultiplier <= 0) {
                    Image(systemName: "sparkle").font(.caption2).foregroundStyle(.secondary)
                }
            }
        } level: {
            stackLevel(scrubField("Emissive Brightness", \.lighting.emissiveMultiplier,
                                  range: Lighting.emissiveMultiplierRange, bar: .emissiveMultiplier,
                                  actionName: "Change Emissive Multiplier", resetName: "Reset Emissive Multiplier",
                                  help: "Scales every glowing surface: the same number as Global's Emissive multiplier. \(Stops.text(lighting.emissiveMultiplier)) from 1."))
        }
    }

    /// A scene number's tile without its name, for a stack row.
    private func stackLevel(_ tile: ScrubField) -> ScrubField {
        var tile = tile
        tile.showsLabel = false
        return tile
    }

    /// What a row's name button shows: its dot, then its name, dimmed for a light that gives
    /// nothing; the whole stretch between Solo and the number takes the click.
    private func stackName<Dot: View>(_ name: String, isDimmed: Bool, @ViewBuilder dot: () -> Dot) -> some View {
        HStack(spacing: 5) {
            dot().frame(width: 12, height: 12)
            Text(name)
                .lineLimit(1)
                .foregroundStyle(isDimmed ? .secondary : .primary)
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }

    /// One row: the switch (or its empty place), Solo, then the dot and name as one button
    /// (made by the caller, so its action is read where it is written: `InspectorCheckboxTests`),
    /// and the brightness at the right. Every row keeps the same columns, so the Solo buttons
    /// and the numbers line up down the stack.
    private func stackRow<Switch: View, Name: View, Level: View>(
        controlName: String, isSelected: Bool, solo: LightSource?, help: String,
        @ViewBuilder toggle: () -> Switch, @ViewBuilder name: () -> Name, @ViewBuilder level: () -> Level
    ) -> some View {
        HStack(spacing: 5) {
            // A place of its own, whatever the switch's own size, so the rows' columns line up.
            Color.clear.frame(width: 16, height: 16).overlay { toggle() }
            if let solo { soloButton(solo, controlName: controlName) } else { Color.clear.frame(width: 18, height: 16) }
            name()
                .buttonStyle(.plain)
                .help(help)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            level().frame(width: 78)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(isSelected ? AnyShapeStyle(.primary.opacity(0.10)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 5))
    }

    /// Solo stays on until it is clicked again (a button held down until step 71b-2a): a
    /// light's brightness can then be scrubbed while it is seen alone. One row at a time.
    private func soloButton(_ source: LightSource, controlName: String) -> some View {
        let isOn = state.soloedSource == source
        return ControlButton("Solo \(controlName)", isOn: isOn, action: { FileMenu.afterEditing { state.toggleSolo(source) } }) {
            Text("S")
                .font(.caption.weight(.bold))
                .frame(width: 18, height: 16)
                .foregroundStyle(isOn ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
                .background(isOn ? AnyShapeStyle(.yellow) : AnyShapeStyle(.primary.opacity(0.08)), in: .rect(cornerRadius: 4))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Solo: show this alone in the picture, with every other light dark, until you click again. Only the window's picture changes: nothing is saved, and a render never sees it.")
        .accessibilityLabel("Solo")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// − removes the light shown, + adds a local bulb.
    private var lightCountButtons: some View {
        let lighting = state.scene.lighting
        return HStack(spacing: 6) {
            Spacer(minLength: 0)
            if case .extra(let index) = state.shownLight {
                ControlButton("Remove Light", action: { FileMenu.afterEditing { state.removeLight(at: index) } }) {
                    Image(systemName: "minus")
                }
                .help(lighting.lights[index].kind == .headlight
                      ? "Remove the headlight, to make room for another light. Switched on again it comes back as it was."
                      : "Remove light \(index + 1).")
                .accessibilityLabel("Remove Light")
            }
            ControlButton("Add Light", action: { FileMenu.afterEditing { state.addLight() } }) {
                Image(systemName: "plus")
            }
            .help("Add a light: a bulb beside the shape, opposite the sun. Kind makes it a light from far away instead.")
            .accessibilityLabel("Add Light")
            .disabled(!state.canAddLight)
        }
        .controlSize(.small)
        .padding(.top, 2)
    }

    // MARK: Stops

    /// A brightness read in stops, with a button to halve it and one to double it (`L12`): a
    /// stop down, a stop up. Under the tiles of the light, the sky or the glow it belongs to.
    func stopsRow(_ source: LightSource, name: String, mark: String) -> some View {
        let brightness = state.scene.lighting.brightness(of: source) ?? 0
        var doubled = state.scene.lighting
        doubled.scaleBrightness(of: source, by: 2)
        return HStack(spacing: 6) {
            Text("\(name): \(Stops.text(brightness))")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .help("Brightness in stops: each stop is a doubling. 0 stops is brightness 1.")
            Spacer(minLength: 0)
            ControlButton("Halve \(name)", action: { FileMenu.afterEditing { state.scaleBrightness(of: source, by: 0.5) } }) {
                Text("½")
            }
            .help("Halve it: one stop down.")
            .disabled(brightness <= 0)
            ControlButton("Double \(name)", action: { FileMenu.afterEditing { state.scaleBrightness(of: source, by: 2) } }) {
                Text("×2")
            }
            .help("Double it: one stop up, as far as its number goes.")
            .disabled(doubled == state.scene.lighting)
        }
        .controlSize(.small)
        .shownWhenAnimated([mark])
    }
}

/// A stack row's dot: the light's color at full strength, as on the light ball (a diamond for a
/// headlight); a gray ring for a light that gives nothing.
private struct LightStackDot: View {
    let colour: SIMD3<Double>
    let isLit: Bool
    let isHeadlight: Bool

    var body: some View {
        let fill = isLit ? Self.colour(colour) : Color(white: 0.35)
        if isHeadlight {
            Rectangle().fill(isLit ? fill : .clear).strokeBorder(isLit ? .black.opacity(0.5) : fill, lineWidth: 1)
                .frame(width: 8, height: 8)
                .rotationEffect(.degrees(45))
        } else {
            Circle().fill(isLit ? fill : .clear).strokeBorder(isLit ? .black.opacity(0.5) : fill, lineWidth: isLit ? 1 : 1.5)
        }
    }

    /// A linear color at full strength; mid gray for black.
    static func colour(_ linear: SIMD3<Double>) -> Color {
        let strongest = linear.max()
        guard strongest >= 0.002 else { return Color(white: 0.35) }
        let c = linear / strongest
        return Color(.sRGBLinear, red: c.x, green: c.y, blue: c.z)
    }
}
