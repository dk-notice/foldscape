import SwiftUI

/// The lights (steps 21b, 23a, 23b, 65b): the sun and up to three extra lights, each a
/// directional light, a free-standing local bulb, or a headlight. The Light Stack
/// (`Inspector+LightStack.swift`, step 71b-2a; a picker until then) lists them with the sky and
/// glowing surfaces, each with its On switch (step 71b-1), Solo and brightness, and chooses the
/// light shown; the light ball shows them all; then the shown light's settings on number tiles
/// (step 71-1). Every change is one undo step (through `AppState.set`).
extension Inspector {
    var lightsSection: some View {
        InspectorSection(title: "Lights", isExpanded: $showsLighting, reset: resetLights,
                         status: InspectorStatus.lights(state.scene.lighting),
                         marks: ["sunIsOn", "sunAzimuth", "sunElevation", "sunFollowsCamera", "sunSize", "sunBrightness",
                                 "sunColour", "lights"]) {
            // The panel's whole width, without a label column: its rows need all of it.
            lightStack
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
                    Text(shownLightName)
                        .fixedSize(horizontal: false, vertical: true)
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

    /// The three tools that work by a click in the picture, one on at a time. A tool that
    /// does nothing for this kind of light is grayed out, unless it is on: then a press still
    /// switches it off.
    private func lightClickButtons(for light: Light) -> some View {
        HStack(spacing: 2) {
            ForEach(LightClickTool.allCases, id: \.self) { tool in
                let isOn = state.viewport.lightClickTool == tool
                ControlButton(tool.controlName, isOn: isOn, action: {
                    FileMenu.afterEditing { state.viewport.lightClickTool = isOn ? nil : tool }
                }) {
                    Text(tool.name)
                        .pillSegment(isSelected: isOn, verticalPadding: 3, cornerRadius: 5)
                        .foregroundStyle(isOn ? Color.accentColor : Color.primary)
                }
                .buttonStyle(.plain)
                .help(tool.help)
                .disabled(!tool.works(on: light) && !isOn)
                .accessibilityLabel(tool.controlName)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(2)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 7))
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
                                    let camera = state.shownScene.camera
                                    let centre = state.shownScene.placement.position
                                    updateLight(choice, actionName: "Change Light Kind") {
                                        $0 = $0.changed(to: newKind, camera: camera, around: centre)
                                    }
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
            stopsRow(.light(choice), name: "Brightness", mark: lightMark(choice, "sunBrightness", "lights[#].brightness"))
            if !isSun && (light.kind == .local || filters) {
                // A light that travels with the camera counts in camera distances (step 78-1).
                let travels = light.placement == .travels
                ScrubFieldRow(marks: [lightMark(choice, extra: "lights[#].localDistance"),
                                      lightMark(choice, extra: "lights[#].localRadius"),
                                      lightMark(choice, extra: "lights[#].referenceDistance")]) {
                    lightTile("Distance", choice, \.localDistance, noun: noun,
                              bar: travels ? .travellingLightDistance : .localLightDistance,
                              mark: lightMark(choice, extra: "lights[#].localDistance"),
                              help: travels
                                  ? "How far the bulb sits from the point the camera looks at, in camera distances: 1 is as far from it as the camera is."
                                  : "How far the bulb sits from the shape's center, in world units. 0 puts it right at the center.")
                    lightTile("Radius", choice, \.localRadius, noun: noun,
                              bar: travels ? .travellingLightRadius : .localLightRadius,
                              mark: lightMark(choice, extra: "lights[#].localRadius"),
                              help: travels
                                  ? "The bulb's radius, in camera distances, so it looks the same size at any zoom. 0: crisp point shadows. Larger: softer shadow edges and wrap."
                                  : "The bulb's physical radius in world units. 0: crisp point shadows. Larger: softer shadow edges and wrap.")
                    lightTile("Full at", choice, \.referenceDistance, noun: noun,
                              bar: travels ? .travellingLightReference : .localLightReference,
                              mark: lightMark(choice, extra: "lights[#].referenceDistance"),
                              help: travels
                                  ? "How far from the bulb a surface gets its full Brightness, in camera distances. Nearer is brighter, farther darker. Grayed out at Fall-off 0, where distance doesn't matter."
                                  : "How far from the bulb a surface gets its full Brightness, in world units. Nearer is brighter, farther darker. Grayed out at Fall-off 0, where distance doesn't matter.")
                        .disabled(light.falloff <= 0 && dimsInertControls)
                }
            }
            if !isSun && (light.kind == .headlight || filters) {
                // Size is on this row for a headlight only: marked for every kind, an animated
                // Size on another kind left the row here with no tiles under Only Animated.
                ScrubFieldRow(marks: [lightMark(choice, extra: "lights[#].distanceAhead")]
                              + (light.kind == .headlight ? [lightMark(choice, "sunSize", "lights[#].size")] : [])) {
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
            }
            if light.kind == .headlight && !filters {
                tileButton("Leave It Here",
                           help: "Leave this lamp where it is now: it becomes a Fixed Local light with the same bulb, fall-off and beam, shining the way the camera looks, so the camera can move on without it. With Lights keys in the Timeline, once this is keyed the lamp rides with the camera up to this moment and stays.") {
                    FileMenu.afterEditing { state.leaveLightHere(choice) }
                }
            }
            if !isSun && (light.kind != .directional || filters) {
                // A headlight's beam and a local light's (step 81-1): the same two numbers.
                ScrubFieldRow(marks: [lightMark(choice, extra: "lights[#].beamWidth"),
                                      lightMark(choice, extra: "lights[#].beamEdge")]) {
                    lightTile("Beam width", choice, \.beamWidth, noun: noun, bar: .beamWidth, unit: "°",
                              mark: lightMark(choice, extra: "lights[#].beamWidth"),
                              help: light.kind == .local
                                  ? "How wide the beam spreads around the way from the bulb to its aim. Narrow: a spotlight. Wide: a floodlight. 360 lights every way."
                                  : "How wide the beam spreads around the way the camera looks. Narrow: a spotlight. Wide: a floodlight. 360 lights every way.")
                    lightTile("Soft edge", choice, \.beamEdge, noun: noun, bar: .beamEdge,
                              mark: lightMark(choice, extra: "lights[#].beamEdge"),
                              help: "0: the beam ends in a sharp circle. 1: it fades gently from the middle. Grayed out for a 360 beam, which has no edge.")
                        .disabled(light.beamWidth >= Light.allRoundBeam && dimsInertControls)
                }
            }
            if !isSun && (light.kind == .local || filters) {
                // Where a local light's beam points. Not grayed out while it shines all round
                // (as it was until step 82): the aim is also what Distance to Aim measures to.
                HStack(spacing: 4) {
                    tileButton("Aim Here",
                               help: "Point this light's beam at the point the camera orbits: the middle of the picture. The beam then stays on that spot when the bulb is moved.") {
                        FileMenu.afterEditing { state.aimLightHere(choice) }
                    }
                    tileButton("Aim at Center",
                               help: "Point this light's beam back at the middle of what the bulb stands around: the shape's center, or the point the camera looks at for a bulb that travels with the camera.") {
                        FileMenu.afterEditing { state.aimLightAtCentre(choice) }
                    }
                    .disabled(light.aimOffset == .zero)
                }
                .marked(lightMark(choice, extra: "lights[#].aimOffset"))
            }
            if light.kind != .headlight && !filters {
                // The tools that work by a click in the picture (step 82). A viewing choice,
                // so nothing of it is on the timeline.
                row("In picture", help: "Tools that work by a click on the surface in the picture: Aim points the beam at the spot, Place puts the bulb off the surface there, Highlight moves the light so its reflection lands there. One is on at a time; Escape switches it off.") {
                    lightClickButtons(for: light)
                }
                // A tool works on the light in view: it goes off with its row (another tab, a
                // collapsed section, a headlight picked), so no click moves a light nobody sees.
                .onDisappear { state.viewport.lightClickTool = nil }
            }
            if light.kind == .local && !filters {
                let travels = light.placement == .travels
                let actionName = "Change Light Distance to Aim"
                ScrubFieldRow {
                    ScrubField(label: "Distance to Aim",
                               value: Binding(
                                   get: {
                                       state.scene.lighting.light(choice)?
                                           .distanceToAim(camera: state.activeViewportCamera,
                                                          around: state.scene.placement.position) ?? 0
                                   },
                                   set: { state.setLightDistanceToAim(choice, $0, actionName: actionName) }),
                               travel: .lightDistanceToAim,
                               help: travels
                                   ? "How far the bulb is from the spot it aims at, in camera distances. Changing it slides the bulb along the line between them; the aim stays. After Place in the picture, this is how far off the surface the bulb stands."
                                   : "How far the bulb is from the spot it aims at, in world units. Changing it slides the bulb along the line between them; the aim stays. After Place in the picture, this is how far off the surface the bulb stands.",
                               // Significant digits, not decimals: in a deep zoom the
                               // distances that matter are far below 0.001.
                               format: .number.precision(.significantDigits(1...4)),
                               onDrag: drag(actionName),
                               // A share of the value a point and a press, with no bar: how
                               // far is far depends on the zoom (`lightDistanceToAim`).
                               scrubPerPoint: Self.distanceToAimPerPoint, nudgeAmount: Self.distanceToAimNudge,
                               showsBar: false)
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
                              help: "Which way round the light comes from, like a compass bearing. With Follows camera on, or a bulb that turns or travels with the camera, 0 is from behind the camera.")
                    lightTile("Elevation", choice, \.elevation, noun: noun, bar: Self.elevationBar, unit: "°",
                              hasDefault: isSun, mark: lightMark(choice, "sunElevation", "lights[#].elevation"),
                              help: "How high the light is: 90 is straight overhead, 0 level with the horizon, below 0 from underneath. Low light gives long shadows.")
                }
                if light.kind == .local {
                    row("Placement", help: "Fixed: the bulb stays where it is in the world. Turns: it turns with the camera as you orbit, around the shape's center. Travels: it rides with the camera like a lamp on an arm, keeping its place in the picture, its size and its fall-off when you orbit, tilt, pan or zoom. Switching doesn't move the light.") {
                        ControlPicker("Placement", selection: Binding(
                            get: { light.placement },
                            set: { placement in
                                // After a half-typed number is sent, so the switch keeps the typed light.
                                FileMenu.afterEditing { state.setLightPlacement(choice, placement) }
                            }
                        ), ["Fixed": Light.Placement.fixed, "Turns": .turns, "Travels": .travels])
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .controlSize(.small)
                    }
                    .marked(lightMark(choice, extra: "lights[#].followsCamera"),
                            lightMark(choice, extra: "lights[#].travelsWithCamera"))
                    if !filters {
                        // Side by side, as the tiles are: a Fixed bulb has nothing to leave.
                        HStack(spacing: 4) {
                            tileButton("Place at Camera",
                                       help: "Drop this bulb at the camera's current position and make it Fixed, so you can back out and leave it inside a hollow.") {
                                // `tileButton` waits for typing too; said here for `InspectorCheckboxTests`.
                                FileMenu.afterEditing { state.placeLightAtCamera(choice) }
                            }
                            if light.placement != .fixed {
                                tileButton("Leave It Here",
                                           help: "Leave this bulb where it is now and make it Fixed, so the camera can move on without it. It keeps its size and fall-off. With Lights keys in the Timeline, once this is keyed the lamp rides with the camera up to this moment and stays.") {
                                    FileMenu.afterEditing { state.leaveLightHere(choice) }
                                }
                            }
                        }
                    }
                } else {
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
                    .marked(lightMark(choice, "sunFollowsCamera", "lights[#].followsCamera"),
                            lightMark(choice, extra: "lights[#].travelsWithCamera"))
                }
            }
        }
    }

    /// Distance to Aim moves one percent of its value for a point of a scrub and five for an
    /// arrow key, the camera Distance tile's speeds.
    private static let distanceToAimPerPoint = 0.01, distanceToAimNudge = 0.05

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
    func defaultLight(for choice: LightChoice) -> Light {
        switch choice {
        case .sun:
            Self.defaultScene.lighting.sun
        case .extra:
            switch state.scene.lighting.light(choice)?.kind {
            case .headlight: Light.headlight
            case .local:
                state.scene.lighting.light(choice)?.placement == .travels ? Light.restingTravellingBulb : Light.restingBulb
            default: Light()
            }
        }
    }

    /// The `SettingName` path of one of the shown light's values: the sun's own name
    /// ("sunAzimuth"), or an extra light's with its index in place of `#` ("lights[1].azimuth").
    /// The sun is always directional, so a headlight's value has no sun name: both are the extra
    /// light's then (`extra:` alone).
    func lightMark(_ choice: LightChoice, _ sun: String, _ extra: String) -> String {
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
