import SwiftUI

/// The lights (steps 21b, 23a, 23b): the sun and up to three extra lights, each a directional
/// light or a headlight. A picker (Sun, 1, 2, 3) chooses the light shown, the light ball shows them
/// all, + adds a fill light, the flashlight switches the headlight on and off, − removes the one
/// shown; then the shown light's settings. Every
/// change is one undo step (through `AppState.set`).
extension Inspector {
    var lightsSection: some View {
        InspectorSection(title: "Lights", isExpanded: $showsLighting, reset: resetLights) {
            // The row's whole width, without a label: beside one, Sun · 1 · 2 and three
            // buttons wanted more than the panel has, and every row shifted sideways.
            lightPicker
            row("Direction", help: LightBall.help) {
                // The ball has no text, so without this the label would sit at its bottom edge.
                LightBall(state: state).alignmentGuide(.firstTextBaseline) { $0.height / 2 + 4 }
            }
            row("", help: "The light the rows below set, and where it shines from.") {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(shownLightName)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        SoloButton(state: state)
                    }
                    // The ball's hidden meanings, said once on screen (owner asked, step 21b).
                    Text("Solid dot: in front. Hollow: behind the shape. Click a dot to pick its light, double-click to flip it.")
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
                .help("Remove light \(index + 1)")
                .accessibilityLabel("Remove Light")
            }
            Button { FileMenu.afterEditing { state.addLight() } } label: {
                Image(systemName: "plus")
            }
            .help("Add a directional light: a fill light opposite the sun, a third as bright")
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
        .help(isOn ? "Switch the headlight off. Its settings come back when it is switched on again"
                   : "Switch the headlight on: a gentle light at the camera that reaches crevices and insides")
        .accessibilityLabel("Headlight")
        .accessibilityValue(isOn ? "On" : "Off")
        .disabled(!state.canSwitchHeadlight)
        if isOn { button.buttonStyle(.borderedProminent) } else { button }
    }

    private var shownLightName: String {
        state.scene.lighting.describe(state.shownLight, seenFrom: state.scene.camera)
    }

    /// The sun back to its default; the extra lights go. The sky stays (its own section).
    private func resetLights() {
        var lighting = state.scene.lighting
        lighting.sun = Lighting().sun
        lighting.lights = []
        state.set(\.lighting, to: lighting, actionName: "Reset Lights")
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
            }
            if light.kind == .directional {
                angleRow("Azimuth", value: lightValue(choice, \.azimuth, actionName: "Change \(noun) Azimuth",
                                                      range: Lighting.sunAzimuthRange),
                         help: "Which way round the light comes from, like a compass bearing. With Follows camera on, 0 is from behind the camera.")
                angleRow("Elevation", value: lightValue(choice, \.elevation, actionName: "Change \(noun) Elevation",
                                                        range: Lighting.sunElevationRange),
                         help: "How high the light is: 90 is straight overhead, 0 level with the horizon, below 0 from underneath. Low light gives long shadows.")
                // After a half-typed azimuth is sent, so the switch keeps the typed light.
                toggleRow("Follows camera", isOn: light.followsCamera,
                          help: "Turns this light with the camera as you orbit, so the picture stays lit from the same side. Azimuth then counts from the camera: 0 is behind it.") {
                    state.setFollowsCamera(choice, $0)
                }
                lightNumberRow("Size", choice, \.size, noun: noun, range: Lighting.sunSizeRange, bar: .lightSize, unit: "°",
                               help: "How big the light looks from the shape. Bigger: softer shadow edges, like a hazy sun. 0: crisp shadows.")
            }
            if light.kind == .headlight {
                lightNumberRow("Distance", choice, \.distanceAhead, noun: noun, range: Light.distanceAheadRange,
                               bar: .headlightDistance,
                               help: "Moves the headlight out from the camera towards its target. 0: flat light from the camera, no shadows. Further: a lantern among the shapes, casting shadows; inside a wall it goes dark.")
                lightNumberRow("Size", choice, \.size, noun: noun, range: Lighting.sunSizeRange, bar: .headlightSize,
                               unit: "°",
                               help: "The bulb's size: bigger gives softer shadows. Greyed out at Distance 0, where the headlight casts no shadows to soften.")
                    .disabled(light.distanceAhead <= 0)
                    .opacity(light.distanceAhead <= 0 ? 0.5 : 1)
                lightNumberRow("Beam width", choice, \.beamWidth, noun: noun, range: Light.beamWidthRange,
                               bar: .beamWidth, unit: "°",
                               help: "How wide the beam spreads around the way the camera looks. Narrow: a spotlight. Wide: a floodlight. 360 lights every way.")
                lightNumberRow("Soft edge", choice, \.beamEdge, noun: noun, range: Light.beamEdgeRange, bar: .beamEdge,
                               help: "0: the beam ends in a sharp circle. 1: it fades gently all the way from the middle. Greyed out for a 360 beam, which has no edge.")
                    .disabled(light.beamWidth >= Light.allRoundBeam)
                    .opacity(light.beamWidth >= Light.allRoundBeam ? 0.5 : 1)
                lightNumberRow("Fall-off", choice, \.falloff, noun: noun, range: Light.falloffRange,
                               bar: .headlightFalloff,
                               help: "0: near and far lit alike, a gentle fill light. 1: like a real lamp, bright up close and fading with distance.")
            }
            lightNumberRow("Brightness", choice, \.brightness, noun: noun, range: Light.brightnessRange,
                           bar: light.kind == .headlight ? .headlightBrightness : .lightBrightness,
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
        }
    }

    private static let lightColourHelp = "The light's color: everything it reaches takes on its tint. Sky's Warm, Neutral and Cool set the sun's too."

    /// A slider row for one number of a light, undone as "Change <noun> <label>".
    private func lightNumberRow(_ label: String, _ choice: LightChoice, _ keyPath: WritableKeyPath<Light, Double>,
                                noun: String, range: ClosedRange<Double>, bar: SliderTravel,
                                unit: String = "", help: String) -> some View {
        let actionName = "Change \(noun) \(label)"
        return numberRow(label, value: lightValue(choice, keyPath, actionName: actionName, range: range),
                         bar: bar, unit: unit, actionName: actionName, help: help)
    }

    /// One number of a light, clamped to `range`. Reads and writes check the light is there, since
    /// an extra light can go (undo, another key) while a box still holds its binding.
    private func lightValue(_ choice: LightChoice, _ keyPath: WritableKeyPath<Light, Double>, actionName: String,
                            range: ClosedRange<Double>) -> Binding<Double> {
        Binding(get: { state.scene.lighting.light(choice)?[keyPath: keyPath] ?? 0 },
                set: { value in updateLight(choice, actionName: actionName) { $0[keyPath: keyPath] = value.clamped(to: range) } })
    }

    private func updateLight(_ choice: LightChoice, actionName: String, _ change: (inout Light) -> Void) {
        var lighting = state.scene.lighting
        guard lighting.light(choice) != nil else { return }
        lighting.changeLight(choice, change)
        state.set(\.lighting, to: lighting, actionName: actionName)
    }

    /// A number box in degrees over any binding (it clamps and records the undo step).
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
