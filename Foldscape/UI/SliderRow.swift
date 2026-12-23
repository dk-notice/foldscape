import SwiftUI

/// One number in the inspector, in one strip: a bar to drag (`SliderBar`) with the label on it,
/// and beside it the number, which is a box for typing an exact value (drawn without a border;
/// click it to type). The box may allow more than the bar (a bar pinned at its end means the
/// value is past it).
///
/// `onDrag(true)` is called when a drag on the bar starts and `onDrag(false)` when it ends,
/// so the owner can make the whole drag one undo step.
struct SliderRow: View {
    let label: String
    @Binding var value: Double
    /// The bar's range, curve and steps (`InspectorBars.swift` for the bars the sheets render).
    let bar: SliderTravel
    /// The tooltip: what the setting does, in a sentence. Required, so a new row can't be added
    /// without one (`InspectorHelpTests`).
    let help: String
    /// Nil: up to 2 decimals for degrees ("°"), up to 3 for anything else.
    var format: FloatingPointFormatStyle<Double>? = nil
    var unit = ""
    /// Resting default in displayed units, for the modified dot and double-click reset.
    var defaultValue: Double? = nil
    var onReset: (() -> Void)? = nil
    var onDrag: (Bool) -> Void = { _ in }

    var body: some View {
        // No label column here (unlike the menus and checkboxes, `InspectorRow`): the bar gets
        // the row's whole width, about twice what it had beside a label, so a pixel of drag
        // moves the value half as far.
        let format = format ?? .number.precision(.fractionLength(unit == "°" ? 0...2 : 0...3))
        HStack(spacing: 4) {
            SliderBar(label: label, value: $value, travel: bar,
                      valueText: unit.isEmpty ? value.formatted(format) : "\(value.formatted(format)) \(unit)",
                      defaultValue: defaultValue, onReset: onReset, onDrag: onDrag)
            NumberField(label: label, value: $value, format: format, registers: false)
                .textFieldStyle(.plain)
                .monospacedDigit()
                .frame(width: 50)
            // Wide enough for "%" and "EV" on one line; "°" and "×" fit easily.
            Text(unit).lineLimit(1).fixedSize().frame(width: 16, alignment: .leading)
                .foregroundStyle(.secondary)
        }
        .help(help)
        // The control channel sets the number as a click on the bar does: one undo step.
        .control(label, .number(value: value, set: { [onDrag, $value] number in
            FileMenu.afterEditing {
                onDrag(true)
                $value.wrappedValue = number
                onDrag(false)
            }
        }))
    }
}
