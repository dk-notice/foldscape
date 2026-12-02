import AppKit
import SwiftUI

/// The inspector's own slider: a flat bar filled up to the value (from zero when the value goes
/// both ways), with a thin line at the value. `overlay` is drawn on the bar (the row's label and
/// number). Why not SwiftUI's `Slider`: it has no fine control, shows no sign, and needs a line
/// of its own in a narrow panel. The arithmetic is `SliderTravel`.
///
/// A press jumps to the pointer, then the drag moves the value from there: full speed near the
/// bar, slower the further the pointer is above or below it. With Option held the press doesn't
/// jump and the drag is ten times finer, so a value can be nudged from where it is.
/// `onDrag(true)` and `onDrag(false)` bracket each press or drag (one undo step).
struct SliderBar<Overlay: View>: View {
    let label: String
    @Binding var value: Double
    let travel: SliderTravel
    var height: CGFloat = 20
    var onDrag: (Bool) -> Void = { _ in }
    @ViewBuilder var overlay: () -> Overlay

    @Environment(\.isEnabled) private var isEnabled
    /// The drag in progress. Kept out of SwiftUI's sight (a plain object, never replaced): only
    /// the value itself should redraw anything at mouse rate (`docs/features/rendering.md`).
    @State private var drag = Drag()

    private final class Drag {
        var isActive = false
        /// The place on the bar, kept apart from the value: the value may snap to steps or be
        /// clamped by its owner, and the drag must not stall on that.
        var fraction = 0.0
        var lastX = 0.0
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let at = travel.fraction(of: value)
            let start = travel.fillStart
            ZStack(alignment: .leading) {
                Rectangle().fill(.quaternary)
                Rectangle().fill(.tint.opacity(0.4))
                    .frame(width: abs(at - start) * width)
                    .offset(x: min(at, start) * width)
                // The value's line; kept inside the bar at both ends.
                Rectangle().fill(.tint)
                    .frame(width: 2)
                    .offset(x: (at * width - 1).clamped(to: 0...max(0, width - 2)))
            }
            .clipShape(.rect(cornerRadius: 4))
            .contentShape(.rect)
            .gesture(dragGesture(width: width))
        }
        .frame(height: height)
        .overlay { overlay().allowsHitTesting(false) }
        .opacity(isEnabled ? 1 : 0.45)
        // VoiceOver, the keyboard and scripted clicks get a standard slider.
        .accessibilityRepresentation {
            Slider(value: Binding(get: { travel.fraction(of: value) },
                                  set: { fraction in
                                      onDrag(true)
                                      value = travel.value(at: fraction)
                                      onDrag(false)
                                  }),
                   in: 0...1)
                .accessibilityLabel(label)
                .accessibilityValue(value.formatted(.number.precision(.fractionLength(0...3))))
        }
    }

    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { gesture in
                let fineKey = NSEvent.modifierFlags.contains(.option)
                if !drag.isActive {
                    drag.isActive = true
                    drag.lastX = gesture.startLocation.x
                    drag.fraction = fineKey || width <= 0
                        ? travel.fraction(of: value)
                        : (gesture.startLocation.x / width).clamped(to: 0...1)
                    onDrag(true)
                    if !fineKey { value = travel.value(at: drag.fraction) }
                }
                let distanceAway = max(0, abs(gesture.location.y - height / 2) - height / 2)
                let moved = SliderTravel.fraction(drag.fraction, movedBy: gesture.location.x - drag.lastX,
                                                  barWidth: width, distanceAway: distanceAway, fineKey: fineKey)
                drag.lastX = gesture.location.x
                guard moved != drag.fraction else { return }
                drag.fraction = moved
                value = travel.value(at: moved)
            }
            .onEnded { _ in
                drag.isActive = false
                onDrag(false)
            }
    }
}
