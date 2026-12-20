import SwiftUI

/// The lights (steps 21b, 23a, 23b): the sun and up to three extra lights, each a directional
/// light or a headlight. A picker (Sun, 1, 2, 3) chooses the light shown, the light ball shows them
/// all, + adds a fill light, the flashlight switches the headlight on and off, − removes the one
/// shown; then the shown light's settings. Every
/// change is one undo step (through `AppState.set`).
extension Inspector {
    var lightsSection: some View {
        InspectorSection(title: "Lights", isExpanded: $showsLighting, reset: resetLights,
                         status: InspectorStatus.lights(state.scene.lighting),
                         marks: ["sunAzimuth", "sunElevation", "sunFollowsCamera", "sunSize", "sunBrightness",
                                 "sunColour", "lights"]) {
            // The row's whole width, without a label: beside one, Sun · 1 · 2 and three
            // buttons wanted more than the panel has, and every row shifted sideways.
            lightPicker
                .modifier(ShowsAnimatedLight(state: state))
            row("Direction", help: LightBall.help) {
                VStack(alignment: .center, spacing: 6) {
                    LightBall(state: state)
                    if let light = state.scene.lighting.light(state.shownLight), light.kind == .directional {
                        lightSidePicker(for: state.shownLight, isBehind: light.isBehindScene(seenFrom: state.scene.camera))
                    }
                }
                // The ball has no text, so without this the label would sit at its bottom edge.
                .alignmentGuide(.firstTextBaseline) { $0.height / 2 - 4 }
            }
            row("", help: "The light the rows below set, and where it shines from.") {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(shownLightName)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        SoloButton(state: state)
                    }
                    Text("Drag to aim · Double-click dot to flip.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            lightRows(state.shownLight)
        }
    }

    /// Sun, 1, 2, 3, then add and remove.
    private var lightPicker: some View {
        HStack(spacing: 6) {
            Picker("Light", selection: Binding(get: { state.shownLight }, set: { state.selectedLight = $0 })) {
                ForEach(state.scene.lighting.choices, id: \.self) { choice in
                    Text(choice.shortName)
                        .help(state.scene.lighting.describe(choice, seenFrom: state.scene.camera))
                        .tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            // Add and the headlight's switch keep their places at the row's end while the picker
            // grows and Remove comes and goes, so pressing the switch twice is on, then off.
            Spacer(minLength: 0)
            if case .extra(let index) = state.shownLight {
                Button { FileMenu.afterEditing { state.removeLight(at: index) } } label: {
                    Image(systemName: "minus")
                }
                .help("Remove light \(index + 1).")
                .accessibilityLabel("Remove Light")
            }
            Button { FileMenu.afterEditing { state.addLight() } } label: {
                Image(systemName: "plus")
            }
            .help("Add a light from far away, like a second sun: a fill light opposite the sun, a third as bright.")
            .accessibilityLabel("Add Light")
            .disabled(!state.canAddLight)
            headlightSwitch
        }
        .controlSize(.small)
    }

    /// On / off for the headlight: blue with a lit torch while there is one. A button, not a
    /// `Toggle`, because the inspector's toggles are its checkboxes (`InspectorCheckboxTests`).
    @ViewBuilder private var headlightSwitch: some View {
        let isOn = state.hasHeadlight
        let button = Button { FileMenu.afterEditing { state.switchHeadlight(on: !isOn) } } label: {
            Image(systemName: isOn ? "flashlight.on.fill" : "flashlight.off.fill")
        }
        .help(isOn ? "Switch the headlight off. Its settings come back when it is switched on again."
                   : "Switch the headlight on: a gentle light at the camera that reaches crevices and insides.")
        .accessibilityLabel("Headlight")
        .accessibilityValue(isOn ? "On" : "Off")
        .disabled(!state.canSwitchHeadlight)
        if isOn { button.buttonStyle(.borderedProminent) } else { button }
    }

    private var shownLightName: String {
        state.scene.lighting.describe(state.shownLight, seenFrom: state.scene.camera)
    }

    /// Explicit Front / Rim toggle directly under the light ball for directional lights.
    /// Solid vs hollow circle mirrors the ball's dot legend; each press is one undo step.
    private func lightSidePicker(for choice: LightChoice, isBehind: Bool) -> some View {
        HStack(spacing: 2) {
            Button { FileMenu.afterEditing { state.setLightSide(choice, behind: false) } } label: {
                Label("Front", systemImage: "circle.fill")
                    .labelStyle(.titleAndIcon)
                    .font(.caption.weight(!isBehind ? .semibold : .medium))
                    .foregroundStyle(!isBehind ? .primary : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                    .background {
                        if !isBehind {
                            RoundedRectangle(cornerRadius: 5).fill(.primary.opacity(0.16))
                        }
                    }
                    .contentShape(.rect(cornerRadius: 5))
            }
            .buttonStyle(.plain)
            .help("Shine this light from the front, lighting the side the camera sees (solid dot).")
            .accessibilityAddTraits(!isBehind ? .isSelected : [])

            Button { FileMenu.afterEditing { state.setLightSide(choice, behind: true) } } label: {
                Label("Rim", systemImage: "circle")
                    .labelStyle(.titleAndIcon)
                    .font(.caption.weight(isBehind ? .semibold : .medium))
                    .foregroundStyle(isBehind ? .primary : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                    .background {
                        if isBehind {
                            RoundedRectangle(cornerRadius: 5).fill(.primary.opacity(0.16))
                        }
                    }
                    .contentShape(.rect(cornerRadius: 5))
            }
            .buttonStyle(.plain)
            .help("Shine this light from behind the shape towards the camera for a rim silhouette (hollow ring).")
            .accessibilityAddTraits(isBehind ? .isSelected : [])
        }
        .imageScale(.small)
        .padding(2)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 7))
        .frame(width: 132)
    }

    /// The sun back to its default; the extra lights go. The sky stays (its own section).
    private func resetLights() {
        state.set(\.lighting, to: state.scene.lighting.withDefaults(.lights), actionName: "Reset Lights")
        state.selectedLight = .sun
        state.lastHeadlight = nil
    }

    @ViewBuilder private func lightRows(_ choice: LightChoice) -> some View {
        if let light = state.scene.lighting.light(choice) {
            let isSun = choice == .sun
            let noun = isSun ? "Sun" : "Light"
            if !isSun {
                row("Kind", help: "Directional: light from far away, like the sun, falling the same way everywhere. Headlight: a lamp that travels with the camera.") {
                    Text(light.kind == .directional ? "Directional"
                         : light.distanceAhead > 0 ? "Headlight, ahead of the camera" : "Headlight, at the camera")
                        .foregroundStyle(.secondary)
                }
                .marked(lightMark(choice, extra: "lights[#].kind"))
            }
            if light.kind == .directional {
                LightAnglesDisclosure(
                    azimuth: light.azimuth,
                    elevation: light.elevation,
                    anglePaths: [
                        lightMark(choice, "sunAzimuth", "lights[#].azimuth"),
                        lightMark(choice, "sunElevation", "lights[#].elevation"),
                    ],
                    isExpanded: $showsLightAngles
                ) {
                    angleRow("Azimuth", value: lightValue(choice, \.azimuth, actionName: "Change \(noun) Azimuth"),
                             help: "Which way round the light comes from, like a compass bearing. With Follows camera on, 0 is from behind the camera.")
                        .marked(lightMark(choice, "sunAzimuth", "lights[#].azimuth"))
                    angleRow("Elevation", value: lightValue(choice, \.elevation, actionName: "Change \(noun) Elevation"),
                             help: "How high the light is: 90 is straight overhead, 0 level with the horizon, below 0 from underneath. Low light gives long shadows.")
                        .marked(lightMark(choice, "sunElevation", "lights[#].elevation"))
                }
                // After a half-typed azimuth is sent, so the switch keeps the typed light.
                toggleRow("Follows camera", isOn: light.followsCamera,
                          help: "Turns this light with the camera as you orbit, so the same side stays lit. Azimuth 0 is then behind the camera.") {
                    state.setFollowsCamera(choice, $0)
                }
                .marked(lightMark(choice, "sunFollowsCamera", "lights[#].followsCamera"))
                lightNumberRow("Size", choice, \.size, noun: noun, bar: .lightSize, unit: "°",
                               mark: lightMark(choice, "sunSize", "lights[#].size"),
                               help: "How big the light looks from the shape. Bigger: softer shadow edges, like a hazy sun. 0: crisp shadows.")
            }
            if light.kind == .headlight {
                lightNumberRow("Distance", choice, \.distanceAhead, noun: noun,
                               bar: .headlightDistance,
                               mark: lightMark(choice, extra: "lights[#].distanceAhead"),
                               help: "How far ahead of the camera the headlight sits; 1 is at the target. 0: flat light, no shadows. Further: a lantern among the shapes, casting shadows.")
                lightNumberRow("Size", choice, \.size, noun: noun, bar: .headlightSize,
                               unit: "°",
                               mark: lightMark(choice, "sunSize", "lights[#].size"),
                               help: "The bulb's size: bigger gives softer shadows. Grayed out at Distance 0, where the headlight casts no shadows to soften.")
                    .disabled(light.distanceAhead <= 0)
                    .opacity(light.distanceAhead <= 0 ? 0.5 : 1)
                lightNumberRow("Beam width", choice, \.beamWidth, noun: noun,
                               bar: .beamWidth, unit: "°",
                               mark: lightMark(choice, extra: "lights[#].beamWidth"),
                               help: "How wide the beam spreads around the way the camera looks. Narrow: a spotlight. Wide: a floodlight. 360 lights every way.")
                lightNumberRow("Soft edge", choice, \.beamEdge, noun: noun, bar: .beamEdge,
                               mark: lightMark(choice, extra: "lights[#].beamEdge"),
                               help: "0: the beam ends in a sharp circle. 1: it fades gently from the middle. Grayed out for a 360 beam, which has no edge.")
                    .disabled(light.beamWidth >= Light.allRoundBeam)
                    .opacity(light.beamWidth >= Light.allRoundBeam ? 0.5 : 1)
                lightNumberRow("Fall-off", choice, \.falloff, noun: noun,
                               bar: .headlightFalloff,
                               mark: lightMark(choice, extra: "lights[#].falloff"),
                               help: "0: near and far lit alike, a gentle fill light. 1: like a real lamp, bright up close and fading with distance.")
            }
            lightNumberRow("Brightness", choice, \.brightness, noun: noun,
                           bar: light.kind == .headlight ? .headlightBrightness : .lightBrightness,
                           mark: lightMark(choice, "sunBrightness", "lights[#].brightness"),
                           help: "How strong this light is. Turn it down to let another light lead; 0 puts it out without removing it.")
            row("Color", help: Self.lightColourHelp) {
                ColourSwatch(label: "\(noun) Color", colour: light.colour,
                             set: { colour in
                                 updateLight(choice, actionName: "Change \(noun) Color") {
                                     $0.colour = colour.clampedComponents(to: Lighting.colourRange)
                                 }
                             },
                             onDrag: drag("Change \(noun) Color"),
                             help: Self.lightColourHelp)
            }
            .marked(lightMark(choice, "sunColour", "lights[#].colour"))
        }
    }

    private static let lightColourHelp = "The light's color: everything it reaches takes on its tint. Sky's Warm, Neutral and Cool set the sun's too."

    /// A slider row for one number of a light, undone as "Change <noun> <label>".
    private func lightNumberRow(_ label: String, _ choice: LightChoice, _ keyPath: WritableKeyPath<Light, Double>,
                                noun: String, bar: SliderTravel,
                                unit: String = "", mark: String, help: String) -> some View {
        let actionName = "Change \(noun) \(label)"
        let fallback = defaultLight(for: choice)[keyPath: keyPath]
        return numberRow(label, value: lightValue(choice, keyPath, actionName: actionName),
                         bar: bar, unit: unit, actionName: actionName,
                         defaultValue: fallback,
                         onReset: {
                             updateLight(choice, actionName: "Reset \(noun) \(label)") {
                                 $0[keyPath: keyPath] = fallback
                                 $0 = $0.clamped()
                             }
                         },
                         help: help)
            .marked(mark)
    }

    /// Resting default for `choice`, used by light slider modified dots and double-click reset.
    private func defaultLight(for choice: LightChoice) -> Light {
        switch choice {
        case .sun:
            Self.defaultScene.lighting.sun
        case .extra:
            state.scene.lighting.light(choice)?.kind == .headlight ? Light.headlight : Light()
        }
    }

    /// The `SettingName` path of one of the shown light's values: the sun's own name
    /// ("sunAzimuth"), or an extra light's with its index in place of `#` ("lights[1].azimuth").
    /// The sun is always directional, so a headlight's value has no sun name: both are the extra
    /// light's then (`extra:` alone).
    private func lightMark(_ choice: LightChoice, _ sun: String, _ extra: String) -> String {
        switch choice {
        case .sun: sun
        case .extra(let index): extra.replacingOccurrences(of: "#", with: "\(index)")
        }
    }

    /// A value only an extra light has: it has no sun name, so the extra light's path is passed for both.
    private func lightMark(_ choice: LightChoice, extra: String) -> String { lightMark(choice, extra, extra) }

    /// One number of a light, made safe by the light's own `clamped()`: a typed azimuth wraps
    /// round (270 → −90), the rest stop at their ends. Reads and writes check the light is there,
    /// since an extra light can go (undo, another key) while a box still holds its binding.
    private func lightValue(_ choice: LightChoice, _ keyPath: WritableKeyPath<Light, Double>,
                            actionName: String) -> Binding<Double> {
        Binding(get: { state.scene.lighting.light(choice)?[keyPath: keyPath] ?? 0 },
                set: { value in
                    updateLight(choice, actionName: actionName) {
                        $0[keyPath: keyPath] = value
                        $0 = $0.clamped()
                    }
                })
    }

    private func updateLight(_ choice: LightChoice, actionName: String, _ change: (inout Light) -> Void) {
        var lighting = state.scene.lighting
        guard lighting.light(choice) != nil else { return }
        lighting.changeLight(choice, change)
        state.set(\.lighting, to: lighting, actionName: actionName)
    }

    /// A number box in degrees over any binding (which keeps the value in range, wrapping an
    /// azimuth round, and records the undo step).
    func angleRow(_ label: String, value: Binding<Double>, help: String) -> some View {
        row(label, help: help) {
            HStack(spacing: 2) {
                NumberField(label: label, value: value,
                            format: .number.precision(.fractionLength(0...2)))
                    .frame(width: 70)
                Text("°").foregroundStyle(.secondary)
            }
        }
    }
}

/// While "only animated" filters the inspector, picks a light that changes in the clip when the
/// picked one doesn't: the section shows only the picked light's rows, so it would be left as its
/// heading and the picker. Only when the filter goes on or what changes in the clip changes, so
/// picking another light by hand still works. The pick stays when the filter goes off.
private struct ShowsAnimatedLight: ViewModifier {
    let state: AppState
    @Environment(\.settingMarks) private var marks
    @Environment(\.filtersInspector) private var filters

    func body(content: Content) -> some View {
        content.onChange(of: filters ? marks.animated : nil, initial: true) { _, animated in
            guard let animated,
                  let light = state.scene.lighting.animatedLight(insteadOf: state.shownLight, animated: animated) else { return }
            state.selectedLight = light
        }
    }
}

/// Collapsible container for a directional light's Azimuth and Elevation number boxes: collapsed by
/// default (showing a compact degree readout) so the live-lit light ball stays primary, and
/// auto-opened whenever Show Only Animated Settings is active or Azimuth / Elevation changes in
/// the clip—without overwriting the user's saved open/closed preference.
struct LightAnglesDisclosure<Content: View>: View {
    let azimuth: Double
    let elevation: Double
    let anglePaths: [String]
    @Binding var isExpanded: Bool
    @ViewBuilder let content: () -> Content

    @Environment(\.settingMarks) private var marks
    @Environment(\.filtersInspector) private var filters

    static func shouldExpand(userExpanded: Bool, filtersInspector: Bool, anglesAnimated: Bool) -> Bool {
        anglesAnimated || (!filtersInspector && userExpanded)
    }

    private static func formatWholeDegrees(_ angle: Double) -> String {
        let normalized = abs(angle) < 0.5 ? 0.0 : angle
        return "\(normalized.formatted(.number.precision(.fractionLength(0))))°"
    }

    var body: some View {
        let anglesAnimated = SettingMarks.covers(marks.animated, any: anglePaths)
        let open = Self.shouldExpand(userExpanded: isExpanded, filtersInspector: filters, anglesAnimated: anglesAnimated)
        if filters {
            if open {
                content()
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Button { FileMenu.afterEditing { isExpanded.toggle() } } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(open ? 90 : 0))
                            .frame(width: 10)
                            .accessibilityHidden(true)
                        Text("Angles")
                            .font(.callout.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 4)
                        Text("\(Self.formatWholeDegrees(azimuth)) · \(Self.formatWholeDegrees(elevation))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 2)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(anglesAnimated)
                .help(anglesAnimated
                      ? "Angles stay open while Azimuth or Elevation changes in the clip."
                      : open ? "Hide exact Azimuth and Elevation number boxes."
                             : "Show exact Azimuth and Elevation number boxes.")
                .accessibilityValue(open ? "Expanded" : "Collapsed")

                if open {
                    content()
                }
            }
        }
    }
}
