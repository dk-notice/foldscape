import AppKit
import SwiftUI

/// The inspector's own slider: a flat bar filled up to the value (from zero when the value goes
/// both ways), with a thin line at the value and the row's label on it. Why not SwiftUI's
/// `Slider`: it has no fine control, shows no sign, and needs a line of its own in a narrow
/// panel. The arithmetic is `SliderTravel`.
///
/// A press jumps to the pointer, then the drag moves the value from there: full speed near the
/// bar, slower the further the pointer is above or below it. With Option held the press doesn't
/// jump and the drag is ten times finer, so a value can be nudged from where it is.
/// `onDrag(true)` and `onDrag(false)` bracket each press or drag (one undo step).
///
/// Known limit: the bar takes no keyboard focus (the number box beside it does); VoiceOver and
/// scripted clicks get a standard slider through `accessibilityRepresentation`.
struct SliderBar: View {
    let label: String
    @Binding var value: Double
    let travel: SliderTravel
    /// The value as the row shows it ("-69.09 °"), for VoiceOver.
    let valueText: String
    var onDrag: (Bool) -> Void = { _ in }

    private let height: CGFloat = 20

    @Environment(\.isEnabled) private var isEnabled
    /// The drag in progress. Kept out of SwiftUI's sight (a plain object, never replaced): only
    /// the value itself should redraw anything at mouse rate (`docs/features/rendering.md`).
    @State private var drag = Drag()

    private final class Drag {
        var isActive = false
        /// True while waiting one turn of the run loop for a focused `NumberField` to commit before
        /// starting `onDrag(true)`, so the typed value lands before this drag's undo step.
        var waitingForTyping = false
        var endedWhileWaiting = false
        var pendingFineKey = false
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
                Rectangle().fill(.tint.opacity(0.45))
                    .frame(width: abs(at - start) * width)
                    .offset(x: min(at, start) * width)
                // The value's line; kept inside the bar at both ends.
                Rectangle().fill(.tint)
                    .frame(width: 2)
                    .offset(x: (at * width - 1).clamped(to: 0...max(0, width - 2)))
            }
            .clipShape(.rect(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.primary.opacity(0.10), lineWidth: 0.75))
            .contentShape(.rect)
            .gesture(dragGesture(width: width))
        }
        .frame(height: height)
        .overlay {
            Text(label).lineLimit(1)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .allowsHitTesting(false)
        }
        .opacity(isEnabled ? 1 : 0.45)
        // A row that goes away mid-drag (its tab switched by a shortcut, its section closed)
        // gets no end of the gesture; without this the undo step would stay open.
        .onDisappear { endDrag() }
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
                .accessibilityValue(valueText)
        }
    }

    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { gesture in
                let fineKey = NSEvent.modifierFlags.contains(.option)
                if !drag.isActive && !drag.waitingForTyping {
                    drag.lastX = gesture.startLocation.x
                    drag.fraction = fineKey || width <= 0
                        ? travel.fraction(of: value)
                        : (gesture.startLocation.x / width).clamped(to: 0...1)
                    if FileMenu.isTyping {
                        // Let the focused NumberField commit on the next SwiftUI pass before
                        // `onDrag(true)` snapshots undo state or writes the dragged value.
                        drag.waitingForTyping = true
                        drag.endedWhileWaiting = false
                        drag.pendingFineKey = fineKey
                        FileMenu.afterEditing {
                            guard drag.waitingForTyping else { return }
                            drag.waitingForTyping = false
                            drag.isActive = true
                            onDrag(true)
                            if drag.pendingFineKey { drag.fraction = travel.fraction(of: value) }
                            if !drag.pendingFineKey { value = travel.value(at: drag.fraction) }
                            if drag.endedWhileWaiting {
                                drag.endedWhileWaiting = false
                                endDrag()
                            }
                        }
                        return
                    }
                    drag.isActive = true
                    onDrag(true)
                    if fineKey {
                        drag.fraction = travel.fraction(of: value)
                    } else {
                        value = travel.value(at: drag.fraction)
                    }
                }
                let distanceAway = max(0, abs(gesture.location.y - height / 2) - height / 2)
                let moved = SliderTravel.fraction(drag.fraction, movedBy: gesture.location.x - drag.lastX,
                                                  barWidth: width, distanceAway: distanceAway, fineKey: fineKey)
                drag.lastX = gesture.location.x
                guard moved != drag.fraction else { return }
                drag.fraction = moved
                if drag.isActive { value = travel.value(at: moved) }
            }
            .onEnded { _ in
                if drag.waitingForTyping {
                    drag.endedWhileWaiting = true
                } else {
                    endDrag()
                }
            }
    }

    private func endDrag() {
        drag.waitingForTyping = false
        drag.endedWhileWaiting = false
        guard drag.isActive else { return }
        drag.isActive = false
        onDrag(false)
    }
}
