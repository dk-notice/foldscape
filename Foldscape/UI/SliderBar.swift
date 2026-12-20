import AppKit
import SwiftUI

/// The inspector's own slider: a flat bar filled up to the value (from zero when the value goes
/// both ways), with a thin line at the value and the row's label on it. Resting bars stay in
/// neutral graphite so the inspector stays calm, brightening to the accent tint only on hover or
/// active drag. Non-default values carry a subtle neutral dot beside the label, and double-clicking
/// the bar resets that parameter back to its default. Why not SwiftUI's `Slider`: it has no fine
/// control, shows no sign, and needs a line of its own in a narrow panel. The arithmetic is
/// `SliderTravel`.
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
    /// The resting default for this parameter (in the same displayed units as `value`), used for
    /// the subtle modified dot and double-click reset. Nil disables both.
    var defaultValue: Double? = nil
    /// Custom reset action for double-click (e.g. a dedicated "Reset <name>" undo step). When nil,
    /// double-clicking resets `value` to `defaultValue` inside `onDrag(true) ... onDrag(false)`.
    var onReset: (() -> Void)? = nil
    var onDrag: (Bool) -> Void = { _ in }

    private let height: CGFloat = 20

    @Environment(\.isEnabled) private var isEnabled
    /// Local hover / drag highlights: flip only on mouse enter/exit or drag start/end, never per
    /// mouse-move pixel (`docs/features/rendering.md`).
    @State private var isHovering = false
    @State private var isDragging = false
    /// The drag in progress. Kept out of SwiftUI's sight (a plain object, never replaced): only
    /// the value itself should redraw anything at mouse rate (`docs/features/rendering.md`).
    @State private var drag = Drag()

    private final class Drag {
        var isActive = false
        /// True when a double-click reset handled the press, ignoring follow-up drag ticks until release.
        var isDoubleClickReset = false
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
        let isActive = isEnabled && (isHovering || isDragging)
        let isModified = SliderTravel.isModified(value, from: defaultValue)
        GeometryReader { geometry in
            let width = geometry.size.width
            let at = travel.fraction(of: value)
            let start = travel.fillStart
            ZStack(alignment: .leading) {
                Rectangle().fill(.primary.opacity(0.07))
                Rectangle().fill(isActive ? AnyShapeStyle(.tint.opacity(0.42)) : AnyShapeStyle(.primary.opacity(0.16)))
                    .frame(width: abs(at - start) * width)
                    .offset(x: min(at, start) * width)
                // The value's line; kept inside the bar at both ends.
                Rectangle().fill(isActive ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.45)))
                    .frame(width: 2)
                    .offset(x: (at * width - 1).clamped(to: 0...max(0, width - 2)))
            }
            .clipShape(.rect(cornerRadius: 5))
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(isActive ? AnyShapeStyle(.tint.opacity(0.45)) : AnyShapeStyle(.primary.opacity(0.10)),
                                  lineWidth: 0.75)
            )
            .contentShape(.rect)
            .onHover { isHovering = $0 }
            .gesture(dragGesture(width: width))
        }
        .frame(height: height)
        .overlay {
            HStack(spacing: 4) {
                Text(label).lineLimit(1)
                if isModified {
                    Circle()
                        .fill(isActive ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.45)))
                        .frame(width: 4, height: 4)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .allowsHitTesting(false)
        }
        .opacity(isEnabled ? 1 : 0.45)
        // A row that goes away mid-drag (its tab switched by a shortcut, its section closed)
        // gets no end of the gesture; without this the undo step would stay open.
        .onDisappear {
            isHovering = false
            endDrag()
        }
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
                .accessibilityValue(isModified ? "\(valueText), modified" : valueText)
        }
    }

    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { gesture in
                if drag.isDoubleClickReset { return }
                let fineKey = NSEvent.modifierFlags.contains(.option)
                if !drag.isActive && !drag.waitingForTyping {
                    if !fineKey, defaultValue != nil, (NSApp.currentEvent?.clickCount ?? 1) >= 2 {
                        drag.isDoubleClickReset = true
                        FileMenu.afterEditing { resetToDefault() }
                        return
                    }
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
                            isDragging = true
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
                    isDragging = true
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
                if drag.isDoubleClickReset {
                    drag.isDoubleClickReset = false
                    return
                }
                if drag.waitingForTyping {
                    drag.endedWhileWaiting = true
                } else {
                    endDrag()
                }
            }
    }

    private func resetToDefault() {
        guard let defaultValue else { return }
        if let onReset {
            onReset()
        } else {
            onDrag(true)
            value = defaultValue
            onDrag(false)
        }
    }

    private func endDrag() {
        drag.isDoubleClickReset = false
        drag.waitingForTyping = false
        drag.endedWhileWaiting = false
        isDragging = false
        guard drag.isActive else { return }
        drag.isActive = false
        onDrag(false)
    }
}
