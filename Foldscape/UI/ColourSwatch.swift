import SwiftUI

/// One scene colour: a small swatch that opens a popover with hue, saturation and
/// brightness sliders.
///
/// Why not SwiftUI's `ColorPicker` (the system colour panel): it reports a stream of
/// changes with no start or end, so it can't make one drag one undo step. These are ordinary
/// `SliderRow`s, so a drag is one step and a typed value is one step, like every other number.
///
/// The popover keeps its own hue, saturation and brightness while open. Recomputing them
/// from the colour each time would lose the hue whenever saturation or brightness touches 0
/// (a grey has no hue), and the hue slider would jump back to red. An outside change (undo,
/// Reset) that the sliders didn't make replaces them.
struct ColourSwatch: View {
    let label: String
    let colour: SIMD3<Double>  // linear light, 0…1
    let set: (SIMD3<Double>) -> Void
    /// `true` when a slider drag starts and `false` when it ends, for one undo step per drag.
    var onDrag: (Bool) -> Void = { _ in }

    @State private var isEditing = false
    @State private var hsb = HSBColour(hue: 0, saturation: 0, brightness: 0)

    var body: some View {
        Button { isEditing = true } label: {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(.sRGBLinear, red: colour.x, green: colour.y, blue: colour.z))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.secondary.opacity(0.5)))
                .frame(width: 26, height: 16)
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
        .popover(isPresented: $isEditing, arrowEdge: .leading) { editor }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.headline)
            SliderRow(label: "Hue", value: component(\.hue, scale: 360), sliderRange: 0...360,
                      format: .number.precision(.fractionLength(0)), unit: "°", onDrag: onDrag)
            SliderRow(label: "Saturation", value: component(\.saturation, scale: 100), sliderRange: 0...100,
                      format: .number.precision(.fractionLength(0)), unit: "%", onDrag: onDrag)
            SliderRow(label: "Brightness", value: component(\.brightness, scale: 100), sliderRange: 0...100,
                      format: .number.precision(.fractionLength(0)), unit: "%", onDrag: onDrag)
        }
        .padding()
        .frame(width: 260)
        .onAppear { hsb = HSBColour(linear: colour) }
        // If the popover closes while a slider is held, the slider may never report its
        // drag's end, and undo would stay waiting for it. Ending it here is harmless when
        // no drag is under way (AppState ignores an end without a start).
        .onDisappear { onDrag(false) }
        .onChange(of: colour) {
            if !Self.matches(hsb.linear, colour) { hsb = HSBColour(linear: colour) }
        }
    }

    /// One slider, shown as 0…`scale` (degrees, percent), clamped to the colour wheel.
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
