import SwiftUI

/// One number in the inspector, in one strip: a bar to drag (`SliderBar`) with the label on it,
/// and beside it the number, which is a box for typing an exact value (drawn without a border;
/// click it to type). The box may allow more than the bar (a bar pinned at its end means the
/// value is past it).
///
/// `onDrag(true)` is called when a drag on the bar starts and `onDrag(false)` when it ends,
/// so the owner can make the whole drag one undo step.
struct SliderRow: View {
    typealias Scale = SliderTravel.Scale

    let label: String
    @Binding var value: Double
    let sliderRange: ClosedRange<Double>
    var scale = Scale.linear
    /// The bar gives whole multiples of this (Iterations: 1). Nil: any value.
    var step: Double? = nil
    /// Nil: up to 2 decimals for degrees ("°"), up to 3 for anything else.
    var format: FloatingPointFormatStyle<Double>? = nil
    var unit = ""
    var onDrag: (Bool) -> Void = { _ in }

    var body: some View {
        // No label column here (unlike the menus and checkboxes, `InspectorRow`): the bar gets
        // the row's whole width, about twice what it had beside a label, so a pixel of drag
        // moves the value half as far.
        HStack(spacing: 4) {
            SliderBar(label: label, value: $value,
                      travel: SliderTravel(range: sliderRange, scale: scale, step: step), onDrag: onDrag) {
                Text(label).lineLimit(1)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            NumberField(label: label, value: $value,
                        format: format ?? .number.precision(.fractionLength(unit == "°" ? 0...2 : 0...3)))
                .textFieldStyle(.plain)
                .monospacedDigit()
                .frame(width: 50)
            // Wide enough for "%" and "EV" on one line; "°" and "×" fit easily.
            Text(unit).lineLimit(1).fixedSize().frame(width: 16, alignment: .leading)
                .foregroundStyle(.secondary)
        }
    }
}
