import SwiftUI

/// The lights (steps 21b, 23a, 23b, 65b): the sun and up to three extra lights, each a
/// directional light, a free-standing local bulb, or a headlight. A picker (Sun, 1, 2, then the
/// headlight's torch) chooses the light shown, the light ball shows them all, + adds a local
/// bulb, − removes the one shown, and each light has an On switch (step 71b-1); then the shown
/// light's settings on number tiles (step 71-1). Every change is one undo step (through `AppState.set`).
extension Inspector {
    var lightsSection: some View {
        InspectorSection(title: "Lights", isExpanded: $showsLighting, reset: resetLights,
                         status: InspectorStatus.lights(state.scene.lighting),
                         marks: ["sunIsOn", "sunAzimuth", "sunElevation", "sunFollowsCamera", "sunSize", "sunBrightness",
                                 "sunColour", "lights"]) {
            // The row's whole width, without a label: beside one, Sun · 1 · 2 and three
            // buttons wanted more than the panel has, and every row shifted sideways.
            lightPicker
                .modifier(ShowsAnimatedLight(state: state))
            row("Direction", help: LightBall.help) {
                VStack(alignment: .center, spacing: 6) {
                    LightBall(state: state)
                    if let light = state.scene.lighting.light(state.shownLight), light.hasDirection {
                        lightSidePicker(for: state.shownLight, isBehind: light.isBehindScene(seenFrom: state.activeViewportCamera))
                    }
                }
                // The ball has no text, so without this the label would sit at its bottom edge.
                .alignmentGuide(.firstTextBaseline) { $0.height / 2 - 4 }
            }
            row("", help: "The light the rows below set, and where it shines from.") {
                VStack(alignment: .leading, spacing: 4) {
                    // The name has a line of its own: beside the switch and Solo a long one
                    // ("Headlight 2: at the camera") broke into four.
                    Text(shownLightName)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        lightSwitch(state.shownLight)
                        Spacer(minLength: 4)
                        SoloButton(state: state)
                    }
                    Text("Drag to aim · Double-click dot to flip.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // A light switched off keeps its settings and they can still be set: dimmed, to say
            // they show nowhere for now.
            lightRows(state.shownLight)
                .opacity(state.scene.lighting.light(state.shownLight)?.isOn == false ? 0.45 : 1)
        }
    }

    /// What a segment of the light picker stands for: a light in the scene, or the place of a
    /// headlight the scene doesn't have yet.
    private enum LightSegment: Hashable {
        case light(LightChoice)
        case newHeadlight
    }

    /// Sun, the extra lights by their place in the list, the headlight last; then remove and add.
    /// The headlight's segment is always there (step 71b-1; a flashlight button at the row's end
    /// until then): with no headlight in the scene, picking it adds one, switched on.
    private var lightPicker: some View {
        let lighting = state.scene.lighting
        let camera = state.activeViewportCamera
        let headlights = lighting.choices.filter { lighting.light($0)?.kind == .headlight }
        var items = lighting.choices.filter { !headlights.contains($0) }.map { choice in
            ControlPicker<LightSegment>.Item(title: choice.shortName, value: .light(choice),
                                             help: lighting.describe(choice, seenFrom: camera))
        }
        items += headlights.map { choice in
            .init(title: "Headlight", value: .light(choice),
                  help: lighting.describe(choice, seenFrom: camera) + (lighting.light(choice)?.isOn == true ? "" : " (off)"),
                  symbol: lighting.light(choice)?.isOn == true ? "flashlight.on.fill" : "flashlight.off.fill")
        }
        if headlights.isEmpty && state.canAddLight {
            items.append(.init(title: "Headlight", value: .newHeadlight,
                               help: "Switch the headlight on: a gentle light at the camera that reaches crevices and insides.",
                               symbol: "flashlight.off.fill"))
        }
        return HStack(spacing: 6) {
            // The boxes below are the picked light's: a half-typed number goes to its own light first.
            ControlPicker("Light", selection: Binding(get: { LightSegment.light(state.shownLight) },
                                                      set: { segment in
                switch segment {
                case .light(let choice): FileMenu.afterEditing { state.viewport.selectedLight = choice }
                case .newHeadlight: FileMenu.afterEditing { state.switchHeadlight(on: true) }
                }
            }), items: items)
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            // A new picker whenever the segments change: reused, AppKit's control kept the
            // torch on the segment where the headlight had been, beside the light now there.
            .id(items.map { "\($0.title) \($0.symbol ?? "")" })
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
    }

    /// The shown light's switch (step 71b-1): off, it lights nothing and keeps its settings.
    @ViewBuilder private func lightSwitch(_ choice: LightChoice) -> some View {
        if let light = state.scene.lighting.light(choice) {
            checkbox("On", isOn: light.isOn,
                     help: "Switch this light off to see the picture without it. Its settings are kept, and saved with the scene.") {
                state.switchLight(choice, on: $0)
            }
            .toggleStyle(.checkbox)
            .labeledContentStyle(.automatic)
            .fixedSize()
            .marked(lightMark(choice, "sunIsOn", "lights[#].isOn"))
        }
    }

    private var shownLightName: String {
        state.scene.lighting.describe(state.shownLight, seenFrom: state.activeViewportCamera)
    }

    private func lightSideButton(_ title: String, symbol: String, behind: Bool, isSelected: Bool,
                                 choice: LightChoice, help: String) -> some View {
        ControlButton(title, value: isSelected ? "selected" : nil,
                      action: { FileMenu.afterEditing { state.setLightSide(choice, behind: behind) } }) {
            Label(title, systemImage: symbol)
                .labelStyle(.titleAndIcon)
                .pillSegment(isSelected: isSelected, verticalPadding: 3, cornerRadius: 5)
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Explicit Front / Rim toggle directly under the light ball for directional and local lights.
    /// Solid vs hollow circle mirrors the ball's dot legend; each press is one undo step.
    private func lightSidePicker(for choice: LightChoice, isBehind: Bool) -> some View {
        HStack(spacing: 2) {
            lightSideButton("Front", symbol: "circle.fill", behind: false, isSelected: !isBehind, choice: choice,
                            help: "Shine this light from the front, lighting the side the camera sees (solid dot).")
            lightSideButton("Rim", symbol: "circle", behind: true, isSelected: isBehind, choice: choice,
                            help: "Shine this light from behind the shape towards the camera for a rim silhouette (hollow ring).")
        }
        .imageScale(.small)
        .padding(2)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 7))
        .frame(width: 132)
    }

    /// The sun back to its default; the extra lights go. The sky stays (Sky Light's own Reset).
    private func resetLights() {
        state.change(\.lighting, actionName: "Reset Lights") { $0 = $0.withDefaults(.lights) }
        state.viewport.selectedLight = .sun
        state.viewport.lastHeadlight = nil
    }

    /// The shown light's settings on tiles (step 71-1): what every light has first (Brightness,
    /// how its shadows soften or its light fades, Color), then what its kind adds, then where
    /// it shines from. With "only animated" on every kind's tiles are offered, since a key may
    /// change the kind, and each row keeps only what changes in the clip.
    @ViewBuilder private func lightRows(_ choice: LightChoice) -> some View {
        if let light = state.scene.lighting.light(choice) {
            let isSun = choice == .sun
            let noun = isSun ? "Sun" : "Light"
            let filters = state.filtersInspector
            if !isSun {
                row("Kind", help: "Directional: light from far away, like the sun, falling the same way everywhere. Local: a free-standing 3D bulb placed around the shape or inside a hollow. Headlight: a lamp that travels with the camera.") {
                    if light.kind == .headlight {
                        Text(light.distanceAhead > 0 ? "Headlight, ahead of the camera" : "Headlight, at the camera")
                            .foregroundStyle(.secondary)
                    } else {
                        ControlPicker("Kind", selection: Binding(
                            get: { light.kind },
                            set: { newKind in
                                FileMenu.afterEditing {
                                    updateLight(choice, actionName: "Change Light Kind") { $0.kind = newKind }
                                }
                            }
                        ), ["Local": Light.Kind.local, "Directional": .directional])
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .controlSize(.small)
                    }
                }
                .marked(lightMark(choice, extra: "lights[#].kind"))
            }
            ScrubFieldRow(marks: [lightMark(choice, "sunBrightness", "lights[#].brightness"),
                                  lightMark(choice, "sunSize", "lights[#].size"),
                                  lightMark(choice, extra: "lights[#].falloff"),
                                  lightMark(choice, "sunColour", "lights[#].colour")]) {
                lightTile("Brightness", choice, \.brightness, noun: noun,
                          bar: light.kind == .headlight ? .headlightBrightness : .lightBrightness,
                          mark: lightMark(choice, "sunBrightness", "lights[#].brightness"),
                          help: "How strong this light is. Turn it down to let another light lead; 0 puts it out without removing it.")
                if light.kind == .directional || (light.kind == .local && filters) {
                    lightTile("Size", choice, \.size, noun: noun, bar: .lightSize, unit: "°",
                              mark: lightMark(choice, "sunSize", "lights[#].size"),
                              help: "How big the light looks from the shape. Bigger: softer shadow edges, like a hazy sun. 0: crisp shadows.")
                }
                if !isSun && (light.kind != .directional || filters) {
                    lightTile("Fall-off", choice, \.falloff, noun: noun, bar: .headlightFalloff,
                              mark: lightMark(choice, extra: "lights[#].falloff"),
                              help: "0: near and far lit alike, a gentle fill light. 1: like a real lamp, bright up close and fading with distance.")
                }
                controlTile("Color", help: Self.lightColourHelp) {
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
            if !isSun && (light.kind == .local || filters) {
                ScrubFieldRow(marks: [lightMark(choice, extra: "lights[#].localDistance"),
                                      lightMark(choice, extra: "lights[#].localRadius")]) {
                    lightTile("Distance", choice, \.localDistance, noun: noun, bar: .localLightDistance,
                              mark: lightMark(choice, extra: "lights[#].localDistance"),
                              help: "How far the bulb sits from the shape's center, in world units. 0 puts it right at the center.")
                    lightTile("Radius", choice, \.localRadius, noun: noun, bar: .localLightRadius,
                              mark: lightMark(choice, extra: "lights[#].localRadius"),
                              help: "The bulb's physical radius in world units. 0: crisp point shadows. Larger: softer shadow edges and wrap.")
                    if light.kind == .local && !filters {
                        tileButton("Place at Camera",
                                   help: "Drop this bulb at the camera's current position and turn Follows camera off, so you can back out and leave it inside a hollow.") {
                            // `tileButton` waits for typing too; said here for `InspectorCheckboxTests`.
                            FileMenu.afterEditing { state.placeLightAtCamera(choice) }
                        }
                    }
                }
            }
            if !isSun && (light.kind == .headlight || filters) {
                ScrubFieldRow(marks: [lightMark(choice, extra: "lights[#].distanceAhead"),
                                      lightMark(choice, "sunSize", "lights[#].size")]) {
                    lightTile("Distance", choice, \.distanceAhead, noun: noun, bar: .headlightDistance,
                              mark: lightMark(choice, extra: "lights[#].distanceAhead"),
                              help: "How far ahead of the camera the headlight sits; 1 is at the target. 0: flat light, no shadows. Further: a lantern among the shapes, casting shadows.")
                    if light.kind == .headlight {
                        lightTile("Size", choice, \.size, noun: noun, bar: .headlightSize, unit: "°",
                              mark: lightMark(choice, "sunSize", "lights[#].size"),
                                  help: "The bulb's size: bigger gives softer shadows. Grayed out at Distance 0, where the headlight casts no shadows to soften.")
                            .disabled(light.distanceAhead <= 0 && dimsInertControls)
                    }
                }
                ScrubFieldRow(marks: [lightMark(choice, extra: "lights[#].beamWidth"),
                                      lightMark(choice, extra: "lights[#].beamEdge")]) {
                    lightTile("Beam width", choice, \.beamWidth, noun: noun, bar: .beamWidth, unit: "°",
                              mark: lightMark(choice, extra: "lights[#].beamWidth"),
                              help: "How wide the beam spreads around the way the camera looks. Narrow: a spotlight. Wide: a floodlight. 360 lights every way.")
                    lightTile("Soft edge", choice, \.beamEdge, noun: noun, bar: .beamEdge,
                              mark: lightMark(choice, extra: "lights[#].beamEdge"),
                              help: "0: the beam ends in a sharp circle. 1: it fades gently from the middle. Grayed out for a 360 beam, which has no edge.")
                        .disabled(light.beamWidth >= Light.allRoundBeam && dimsInertControls)
                }
            }
            if light.hasDirection || filters {
                // The ball above aims by eye; these two are the same aim as numbers.
                ScrubFieldRow(marks: [lightMark(choice, "sunAzimuth", "lights[#].azimuth"),
                                      lightMark(choice, "sunElevation", "lights[#].elevation")]) {
                    // Only the sun has an aim to go back to: a new light is placed against the
                    // sun as it then is (`Light.bulb`), not at fixed angles.
                    lightTile("Azimuth", choice, \.azimuth, noun: noun, bar: Self.azimuthBar, unit: "°",
                              hasDefault: isSun, mark: lightMark(choice, "sunAzimuth", "lights[#].azimuth"),
                              help: "Which way round the light comes from, like a compass bearing. With Follows camera on, 0 is from behind the camera.")
                    lightTile("Elevation", choice, \.elevation, noun: noun, bar: Self.elevationBar, unit: "°",
                              hasDefault: isSun, mark: lightMark(choice, "sunElevation", "lights[#].elevation"),
                              help: "How high the light is: 90 is straight overhead, 0 level with the horizon, below 0 from underneath. Low light gives long shadows.")
                }
                // After a half-typed azimuth is sent, so the switch keeps the typed light.
                checkbox("Follows camera", isOn: light.followsCamera,
                         help: "Turns this light with the camera as you orbit, so the same side stays lit. Azimuth 0 is then behind the camera.") {
                    state.setFollowsCamera(choice, $0)
                }
                // Outside a labelled row a checkbox would take the inspector's row style
                // itself, its title in the label column (as `foldSwitch` says).
                .toggleStyle(.checkbox)
                .labeledContentStyle(.automatic)
                .frame(maxWidth: .infinity, alignment: .leading)
                .marked(lightMark(choice, "sunFollowsCamera", "lights[#].followsCamera"))
            }
        }
    }

    private static let lightColourHelp = "The light's color: everything it reaches takes on its tint. Mood's Warm, Neutral and Cool set the sun's too."

    /// All the way round and from straight below to straight above. A typed azimuth past an end
    /// wraps (`Light.clamped()`); a scrub stops at the end.
    private static let azimuthBar = SliderTravel(range: -180...180)
    private static let elevationBar = SliderTravel(range: Lighting.sunElevationRange)

    /// One number of a light as a tile, undone as "Change <noun> <label>"; Option-click puts
    /// back what a new light of its kind starts with, unless the number has no such value
    /// (`hasDefault`: then no modified dot either).
    private func lightTile(_ label: String, _ choice: LightChoice, _ keyPath: WritableKeyPath<Light, Double>,
                           noun: String, bar: SliderTravel, unit: String = "", hasDefault: Bool = true,
                           mark: String, help: String) -> some View {
        let actionName = "Change \(noun) \(label)"
        let fallback = defaultLight(for: choice)[keyPath: keyPath]
        let reset = {
            updateLight(choice, actionName: "Reset \(noun) \(label)") {
                $0[keyPath: keyPath] = fallback
                $0 = $0.clamped()
            }
        }
        return ScrubField(label: label, value: lightValue(choice, keyPath, actionName: actionName),
                          travel: bar, help: help, format: NumberField.format(unit: unit),
                          defaultValue: hasDefault ? fallback : nil,
                          onReset: hasDefault ? reset : nil,
                          onDrag: drag(actionName), unit: unit)
            .marked(mark)
    }

    /// Resting default for `choice`, used by light slider modified dots and double-click reset.
    private func defaultLight(for choice: LightChoice) -> Light {
        switch choice {
        case .sun:
            Self.defaultScene.lighting.sun
        case .extra:
            switch state.scene.lighting.light(choice)?.kind {
            case .headlight: Light.headlight
            case .local: Light.restingBulb
            default: Light()
            }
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
    func lightValue(_ choice: LightChoice, _ keyPath: WritableKeyPath<Light, Double>,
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
        state.change(\.lighting, actionName: actionName) { $0.changeLight(choice, change) }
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
            state.viewport.selectedLight = light
        }
    }
}
