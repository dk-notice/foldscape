import SwiftUI

/// One number in the inspector: a label, a slider for quick exploring and a box for typing
/// an exact value. The box may allow more than the slider (a slider pinned at its end
/// means the value is past it).
///
/// `onDrag(true)` is called when a slider drag starts and `onDrag(false)` when it ends,
/// so the owner can make the whole drag one undo step.
struct SliderRow: View {
    enum Scale { case linear, logarithmic }

    let label: String
    @Binding var value: Double
    let sliderRange: ClosedRange<Double>
    var scale = Scale.linear
    /// Nil: up to 2 decimals for degrees ("°"), up to 3 for anything else.
    var format: FloatingPointFormatStyle<Double>? = nil
    var unit = ""
    var onDrag: (Bool) -> Void = { _ in }

    var body: some View {
        // The label in the form's left column; on the right, the box on the label's line and the
        // slider on its own line under it, so it gets the whole right column: beside the box it would
        // be a few dozen points long, and a few pixels would sweep the whole range.
        LabeledContent(label) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 2) {
                    NumberField(label: label, value: $value,
                                format: format ?? .number.precision(.fractionLength(unit == "°" ? 0...2 : 0...3)))
                        .frame(width: 70)
                    // Wide enough for "%" and "EV" on one line; "°" and "×" fit easily.
                    Text(unit).lineLimit(1).fixedSize().frame(width: 16, alignment: .leading)
                        .foregroundStyle(.secondary)
                }
                Slider(value: sliderValue, in: sliderBounds, onEditingChanged: onDrag)
                    .controlSize(.small)
                    .labelsHidden()
                    .accessibilityLabel(label)
            }
        }
    }

    /// A logarithmic slider moves in powers of ten, so 0.01–0.1 gets as much travel as 1–10.
    private var sliderBounds: ClosedRange<Double> {
        switch scale {
        case .linear: sliderRange
        case .logarithmic: log10(sliderRange.lowerBound)...log10(sliderRange.upperBound)
        }
    }

    private var sliderValue: Binding<Double> {
        switch scale {
        case .linear: $value
        case .logarithmic: Binding(get: { log10(value) }, set: { value = pow(10, $0) })
        }
    }
}
