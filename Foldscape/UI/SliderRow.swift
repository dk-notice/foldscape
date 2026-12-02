import SwiftUI

/// One number in the inspector: a label, a slider for quick exploring and a box for typing
/// an exact value. The box may allow more than the slider (a slider pinned at its end
/// means the value is past it).
///
/// `onDrag(true)` is called when a slider drag starts and `onDrag(false)` when it ends,
/// so the owner can make the whole drag one undo step.
struct SliderRow: View {
    typealias Scale = SliderTravel.Scale

    let label: String
    @Binding var value: Double
    let sliderRange: ClosedRange<Double>
    var scale = Scale.linear
    /// Nil: up to 2 decimals for degrees ("°"), up to 3 for anything else.
    var format: FloatingPointFormatStyle<Double>? = nil
    var unit = ""
    var onDrag: (Bool) -> Void = { _ in }

    // TRIAL (step 28a): which look to show; removed once the owner has picked.
    @AppStorage("trial.sliderLook") private var look = "A"

    private var travel: SliderTravel { SliderTravel(range: sliderRange, scale: scale) }
    private var numberFormat: FloatingPointFormatStyle<Double> {
        format ?? .number.precision(.fractionLength(unit == "°" ? 0...2 : 0...3))
    }

    var body: some View {
        switch look {
        case "B": stripRow
        case "C": columnRow
        default: twoLineRow
        }
    }

    /// B: one strip. The label on the bar, the number beside it.
    private var stripRow: some View {
        HStack(spacing: 4) {
            SliderBar(label: label, value: $value, travel: travel, onDrag: onDrag) {
                Text(label).lineLimit(1)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            NumberField(label: label, value: $value, format: numberFormat)
                .textFieldStyle(.plain)
                .monospacedDigit()
                .frame(width: 50)
            Text(unit).lineLimit(1).fixedSize().frame(width: 16, alignment: .leading)
                .foregroundStyle(.secondary)
        }
    }

    /// C: the label in the form's left column; bar and box share the line.
    private var columnRow: some View {
        LabeledContent(label) {
            HStack(spacing: 4) {
                SliderBar(label: label, value: $value, travel: travel, height: 16, onDrag: onDrag) { EmptyView() }
                NumberField(label: label, value: $value, format: numberFormat)
                    .frame(width: 58)
                Text(unit).lineLimit(1).fixedSize().frame(width: 16, alignment: .leading)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// A: today's row.
    private var twoLineRow: some View {
        LabeledContent(label) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 2) {
                    NumberField(label: label, value: $value, format: numberFormat)
                        .frame(width: 70)
                    Text(unit).lineLimit(1).fixedSize().frame(width: 16, alignment: .leading)
                        .foregroundStyle(.secondary)
                }
                Slider(value: Binding(get: { travel.fraction(of: value) }, set: { value = travel.value(at: $0) }),
                       in: 0...1, onEditingChanged: onDrag)
                    .controlSize(.small)
                    .labelsHidden()
                    .accessibilityLabel(label)
            }
        }
    }
}
