import SwiftUI

/// One scene colour: a small swatch that opens a popover with a color wheel (hue and saturation,
/// `ColourWheel`), a brightness slider, and boxes for typing exact hue, saturation and brightness.
/// On-screen text says "color" (US spelling); code and file keys keep "colour" (`AGENTS.md`).
///
/// Why not SwiftUI's `ColorPicker` (the system color panel): it reports a stream of
/// changes with no start or end, so it can't make one drag one undo step. Here a wheel or slider
/// drag is one step and a typed value is one step, like every other number.
///
/// The popover keeps its own hue, saturation and brightness while open. Recomputing them
/// from the colour each time would lose the hue whenever saturation or brightness touches 0
/// (a grey has no hue), and the wheel's ring would jump back to red. An outside change (undo,
/// Reset) that the popover didn't make replaces them.
struct ColourSwatch: View {
    let label: String
    let colour: SIMD3<Double>  // linear light, 0…1
    let set: (SIMD3<Double>) -> Void
    /// `true` when a slider drag starts and `false` when it ends, for one undo step per drag.
    var onDrag: (Bool) -> Void = { _ in }
    /// Reorder, duplicate, and remove actions for a gradient stop (shown in the popover header and context menu).
    var stopActions: StopActions? = nil
    /// The swatch's tooltip; nil shows its label ("Gradient Color 2"), to tell apart the swatches
    /// of a row that has several.
    var help: String? = nil
    /// A light's color: the editor also has a Temperature strip (step 84).
    var hasTemperature = false

    /// Move, duplicate, and remove controls for an individual gradient stop.
    struct StopActions {
        let canMoveLeft: Bool
        let canMoveRight: Bool
        var canDuplicate: Bool = false
        let canRemove: Bool
        let moveLeft: () -> Void
        let moveRight: () -> Void
        var duplicate: (() -> Void)? = nil
        let remove: () -> Void
    }

    /// A gradient stop's normalized position (`0…1`) and how to edit it, for the editor of a
    /// stop on the ramp (`GradientRampEditor`).
    struct PositionEditing {
        let value: Double
        let set: (Double) -> Void
        let onDrag: (Bool) -> Void
    }

    /// A gradient stop's emission brightness (step 50) and how to change it.
    struct EmissionEditing {
        let value: Double
        let set: (Double) -> Void
        let onDrag: (Bool) -> Void
    }

    @State private var isEditing = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlRegister) private var controlRegister

    var body: some View {
        Button { isEditing = true } label: {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(.sRGBLinear, red: colour.x, green: colour.y, blue: colour.z))
                .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(.secondary.opacity(0.5)) }
                .frame(width: 26, height: 16)
        }
        .buttonStyle(.plain)
        .help(help ?? label)
        .accessibilityLabel(label)
        // The control channel sets the color as one wheel drag does (one undo step), and `press`
        // toggles the swatch's editor popover open or closed.
        .control(label, .colour(value: colour, set: { [set, onDrag] colour in
            FileMenu.afterEditing {
                onDrag(true)
                set(colour)
                onDrag(false)
            }
        }, openEditor: {
            isEditing.toggle()
        }))
        .popover(isPresented: $isEditing, arrowEdge: .leading) {
            ColourEditorPopover(
                label: label,
                colour: colour,
                set: set,
                onDrag: onDrag,
                stopActions: stopActions,
                hasTemperature: hasTemperature,
                close: { isEditing = false }
            )
            .preferredColorScheme(colorScheme)
            .environment(\.controlRegister, controlRegister)
            .environment(\.controlSection, label)
            .environment(\.controlIsInRows, false)
            .environment(\.controlIsInPopover, true)
        }
        .onChange(of: isEditing) { _, open in
            if !open { controlRegister?.removeSection(label) }
        }
        .contextMenu {
            if let stopActions {
                Button("Move Left") { stopActions.moveLeft() }
                    .disabled(!stopActions.canMoveLeft)
                Button("Move Right") { stopActions.moveRight() }
                    .disabled(!stopActions.canMoveRight)
                if let duplicate = stopActions.duplicate {
                    Button("Duplicate Stop") { duplicate() }
                        .disabled(!stopActions.canDuplicate)
                }
                Divider()
                Button("Remove Stop", role: .destructive) { stopActions.remove() }
                    .disabled(!stopActions.canRemove)
            }
        }
    }
}

/// Shared color-wheel popover body used by both `ColourSwatch` and `GradientRampEditor` stop pins.
struct ColourEditorPopover: View {
    let label: String
    let colour: SIMD3<Double>
    let set: (SIMD3<Double>) -> Void
    var onDrag: (Bool) -> Void = { _ in }
    var position: ColourSwatch.PositionEditing? = nil
    var emission: ColourSwatch.EmissionEditing? = nil
    var stopActions: ColourSwatch.StopActions? = nil
    var hasTemperature = false
    let close: () -> Void

    @State private var ownDrag = OwnDrag()
    @State private var hsb = HSBColour(hue: 0, saturation: 0, brightness: 0)
    /// The color the Temperature strip just wrote, until `colour` comes back as it: the
    /// strip reads its number from the color, and the new one arrives a pass or two after
    /// the write (the control channel read the old temperature back as its reply).
    @State private var writtenByTemperature: SIMD3<Double>?

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Text(label).font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let stopActions {
                    HStack(spacing: 3) {
                        ControlButton("Move Left") {
                            stopActions.moveLeft()
                            closeAfterTyping()
                        } label: {
                            Image(systemName: "arrow.left")
                        }
                        .disabled(!stopActions.canMoveLeft)
                        .help("Swap this color stop left (keeps its emission paired).")
                        .accessibilityLabel("Move Left")

                        ControlButton("Move Right") {
                            stopActions.moveRight()
                            closeAfterTyping()
                        } label: {
                            Image(systemName: "arrow.right")
                        }
                        .disabled(!stopActions.canMoveRight)
                        .help("Swap this color stop right (keeps its emission paired).")
                        .accessibilityLabel("Move Right")

                        if let duplicate = stopActions.duplicate {
                            ControlButton("Duplicate Stop") {
                                duplicate()
                                closeAfterTyping()
                            } label: {
                                Image(systemName: "plus.square.on.square")
                            }
                            .disabled(!stopActions.canDuplicate)
                            .help("Duplicate this color stop beside it (up to 8 colors).")
                            .accessibilityLabel("Duplicate Stop")
                        }

                        ControlButton("Remove Stop", role: .destructive) {
                            stopActions.remove()
                            close()
                        } label: {
                            Image(systemName: "trash")
                        }
                        .disabled(!stopActions.canRemove)
                        .help("Remove this color stop (minimum 2 colors).")
                        .accessibilityLabel("Remove Stop")
                    }
                    .controlSize(.small)
                }
            }
            ColourWheel(hsb: Binding(get: { hsb }, set: { hsb = $0; set($0.linear) }), onDrag: ownDrag.tracking(onDrag))
            // The app's own bar, as Position and Emission below: Option drags finely.
            SliderBar(label: "Brightness", value: component(\.brightness, scale: 100),
                      travel: SliderTravel(range: 0...100),
                      valueText: "\((hsb.brightness * 100).formatted(.number.precision(.fractionLength(0)))) %",
                      onDrag: ownDrag.tracking(onDrag))
            .help("Brightness. Hold Option to drag finely.")
            HStack(spacing: 10) {
                numberBox("H", "Hue", \.hue, scale: 360, unit: "°")
                numberBox("S", "Saturation", \.saturation, scale: 100, unit: "%")
                numberBox("B", "Brightness", \.brightness, scale: 100, unit: "%")
            }
            if hasTemperature {
                temperatureRow
            }
            if let position {
                Divider()
                SliderRow(
                    label: "Position",
                    value: Binding(
                        get: { position.value * 100 },
                        set: { position.set(($0 / 100).clamped(to: Material.gradientPositionRange)) }
                    ),
                    bar: SliderTravel(range: 0...100),
                    help: "Where this stop sits along the gradient (0% to 100%).",
                    unit: "%",
                    onDrag: ownDrag.tracking(position.onDrag)
                )
            }
            if let emission {
                Divider()
                SliderRow(
                    label: "Emission",
                    value: Binding(
                        get: { emission.value },
                        set: { emission.set($0.clamped(to: Material.emissionRange)) }
                    ),
                    bar: .emission,
                    help: Inspector.emissionHelp,
                    defaultValue: 0,
                    onDrag: ownDrag.tracking(emission.onDrag)
                )
            }
        }
        .padding()
        .frame(width: 254)
        .onAppear { hsb = HSBColour(linear: colour) }
        // If the popover closes while a slider is held, the slider may never report its
        // drag's end, and undo would stay waiting for it.
        .onDisappear { ownDrag.endIfOpen() }
        .onChange(of: colour) {
            writtenByTemperature = nil
            if !Self.matches(hsb.linear, colour) { hsb = HSBColour(linear: colour) }
        }
    }

    /// A second way to set a light's color: the color of a glowing body at a temperature
    /// (`ColourTemperature`). It writes hue and saturation and keeps the brightness, as the
    /// wheel does; nothing but the color is stored, so the strip shows the temperature
    /// nearest to the color, with "≈" when the color isn't a temperature's (a green).
    private var temperatureRow: some View {
        // A black has no color to read: then the hue and saturation the editor still holds.
        let colour = writtenByTemperature ?? colour
        let shown = ColourTemperature.nearest(to: colour)
            ?? ColourTemperature.nearest(to: HSBColour(hue: hsb.hue, saturation: hsb.saturation, brightness: 1).linear)
        return SliderRow(
            label: "Temperature",
            value: Binding(
                get: { shown?.kelvin ?? Self.white },
                set: { kelvin in
                    let kelvin = kelvin.clamped(to: ColourTemperature.range)
                    let full = HSBColour(linear: ColourTemperature.colour(kelvin: kelvin))
                    hsb.hue = full.hue
                    hsb.saturation = full.saturation
                    // The color itself is worked out in linear light, where keeping the
                    // largest channel keeps the temperature exact at any brightness; through
                    // hue and saturation a dark color would drift (the screen curve's toe).
                    let written = ColourTemperature.colour(kelvin: kelvin, asBrightAs: colour)
                    // Nil when it is the color the view already holds: no change will come
                    // back to clear it, and an older write still waiting must not stay shown.
                    writtenByTemperature = written == self.colour ? nil : written
                    set(written)
                }
            ),
            bar: Self.temperatureBar,
            help: "The color of a lamp at this temperature: low is candle orange, about 6500 K is white, high is shade blue. It sets the color above and keeps its brightness. ≈ marks the nearest temperature to a color that isn't a lamp's.",
            format: .number.precision(.fractionLength(0)).grouping(.never),
            unit: "K",
            onDrag: ownDrag.tracking(onDrag),
            track: Self.temperatureTrack,
            prefix: shown?.isOnCurve == false ? "≈" : ""
        )
    }

    /// A guard only: a color at full brightness always has a nearest temperature, so a
    /// black opened in the editor reads white's (about 6535 K).
    private static let white = 6500.0
    /// Even in 1 / temperature, in steps of 50 K.
    private static let temperatureBar = SliderTravel(range: ColourTemperature.range, scale: .reciprocal, step: 50)
    /// The bar's own colors, at even places along it.
    private static let temperatureTrack: [Color] = (0...16).map { place in
        let c = ColourTemperature.colour(kelvin: temperatureBar.value(at: Double(place) / 16))
        return Color(.sRGBLinear, red: c.x, green: c.y, blue: c.z)
    }

    /// Closes the popover once a number typed in it without Return has landed and the button's
    /// own action has run: that action waits a turn for the number (`FileMenu.afterEditing`),
    /// and a popover closed in the turn of the click took its boxes away before they sent it.
    private func closeAfterTyping() {
        FileMenu.afterEditing { close() }
    }

    /// A small box for typing one component exactly: "H 30 °".
    private func numberBox(_ letter: String, _ name: String, _ keyPath: WritableKeyPath<HSBColour, Double>,
                           scale: Double, unit: String) -> some View {
        HStack(spacing: 2) {
            Text(letter).foregroundStyle(.secondary)
            NumberField(label: name, value: component(keyPath, scale: scale),
                        format: .number.precision(.fractionLength(0)))
                .frame(width: 40)
            Text(unit).foregroundStyle(.secondary)
        }
        .help(name)
    }

    /// One component, shown as 0…`scale` (degrees, percent), clamped to the colour wheel.
    private func component(_ keyPath: WritableKeyPath<HSBColour, Double>, scale: Double) -> Binding<Double> {
        Binding(get: { hsb[keyPath: keyPath] * scale },
                set: { newValue in
                    hsb[keyPath: keyPath] = (newValue / scale).clamped(to: 0...1)
                    set(hsb.linear)
                })
    }

    /// Equal apart from rounding in the round trip through hue, saturation and brightness.
    private static func matches(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool {
        let d = abs(a - b)
        return max(d.x, d.y, d.z) < 1e-6
    }
}
