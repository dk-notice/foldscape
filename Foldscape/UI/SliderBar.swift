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
/// A click jumps to the pointer; dragging starts immediately and moves the value from there: full
/// speed near the bar, slower the further the pointer is above or below it. With Option held the
/// press doesn't jump and the drag is ten times finer, so a value can be nudged from where it is.
/// Double-clicking the bar resets that parameter back to its default without jumping first.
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
    /// Colors to paint along the bar's bottom edge, left to right, for a bar whose places mean
    /// colors (a light's Temperature). The bar then has no fill: a fill up to the value would
    /// say "this much", and a temperature is a place, not an amount.
    var track: [Color]? = nil

    private let height: CGFloat = 20

    @Environment(\.isEnabled) private var isEnabled
    /// Local hover / drag highlights: flip only on mouse enter/exit or drag start/end, never per
    /// mouse-move pixel (`docs/features/rendering.md`).
    @State private var isHovering = false
    @State private var isDragging = false
    /// Resets automatically to `false` if SwiftUI cancels the drag mid-flight (app switch, alert)
    /// so `onDrag(false)` always closes the undo step even when `.onEnded` never fires.
    @GestureState private var gestureIsLive = false
    /// The drag in progress. Kept out of SwiftUI's sight (a plain object, never replaced): only
    /// the value itself should redraw anything at mouse rate (`docs/features/rendering.md`).
    @State private var drag = Drag()

    private final class Drag {
        /// The undo step: opened once, closed once, and held back one turn while a focused
        /// `NumberField` commits, so the typed value lands before this drag's step.
        var edit = EditDrag()
        /// Set whenever a real drag moves past `minimumDistance` so a short drag never also fires a
        /// trailing tap gesture on release.
        var didDrag = false
        /// Whether Option was down when a drag that waited for typing began.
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
                if let track {
                    LinearGradient(colors: track, startPoint: .leading, endPoint: .trailing)
                        .frame(height: 4)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                } else {
                    Rectangle().fill(isActive ? AnyShapeStyle(.tint.opacity(0.42)) : AnyShapeStyle(.primary.opacity(0.16)))
                        .frame(width: abs(at - start) * width)
                        .offset(x: min(at, start) * width)
                }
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
            .gesture(tapGesture(width: width))
            .simultaneousGesture(dragGesture(width: width))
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
        .onChange(of: gestureIsLive) { _, live in
            if !live { gestureEnded() }
        }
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

    /// Disambiguates double-click reset from single-click jump before mutating `value`, so a
    /// double-click never jumps on click 1, never restarts accumulation twice, and records at most
    /// one undo step (zero when already at default).
    private func tapGesture(width: CGFloat) -> some Gesture {
        let singleTap = SpatialTapGesture(count: 1).onEnded { event in
            if drag.didDrag {
                drag.didDrag = false
                return
            }
            guard !NSEvent.modifierFlags.contains(.option), width > 0 else { return }
            let fraction = (event.location.x / width).clamped(to: 0...1)
            FileMenu.afterEditing {
                onDrag(true)
                value = travel.value(at: fraction)
                onDrag(false)
            }
        }
        let doubleTap = TapGesture(count: 2).onEnded {
            if drag.didDrag {
                drag.didDrag = false
                return
            }
            guard !NSEvent.modifierFlags.contains(.option), defaultValue != nil else { return }
            FileMenu.afterEditing { resetToDefault() }
        }
        return doubleTap.exclusively(before: singleTap)
    }

    /// Starts as soon as the pointer moves 2 pt so drags have zero tap-disambiguation latency
    /// while bare clicks and double-clicks resolve cleanly in `tapGesture`.
    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .updating($gestureIsLive) { _, live, _ in live = true }
            .onChanged { gesture in
                let fineKey = NSEvent.modifierFlags.contains(.option)
                let movement = drag.edit.moved(isTyping: FileMenu.isTyping, drops: DroppedEditDrags.count)
                // An undo with the button still down dropped this drag: the rest of it moves nothing.
                if movement == .dropped { return }
                if movement != .underway {
                    drag.didDrag = true
                    drag.lastX = gesture.startLocation.x
                    drag.fraction = fineKey || width <= 0
                        ? travel.fraction(of: value)
                        : (gesture.startLocation.x / width).clamped(to: 0...1)
                }
                switch movement {
                case .waitForTyping:
                    // Let the focused NumberField commit on the next SwiftUI pass before
                    // `onDrag(true)` snapshots undo state or writes the dragged value.
                    drag.pendingFineKey = fineKey
                    FileMenu.afterEditing {
                        let after = drag.edit.typingLanded(drops: DroppedEditDrags.count)
                        guard after != .calledOff else { return }
                        beginDrag(fineKey: drag.pendingFineKey)
                        if after == .openThenEnd { endDrag() }
                    }
                    return
                case .open:
                    beginDrag(fineKey: fineKey)
                case .underway, .dropped:
                    break
                }
                let distanceAway = max(0, abs(gesture.location.y - height / 2) - height / 2)
                let moved = SliderTravel.fraction(drag.fraction, movedBy: gesture.location.x - drag.lastX,
                                                  barWidth: width, distanceAway: distanceAway, fineKey: fineKey)
                drag.lastX = gesture.location.x
                guard moved != drag.fraction else { return }
                drag.fraction = moved
                if drag.edit.isOpen { value = travel.value(at: moved) }
            }
            .onEnded { _ in gestureEnded() }
    }

    /// The undo step has just opened: a plain press jumps to the pointer, a fine one (Option)
    /// starts from where the value is.
    private func beginDrag(fineKey: Bool) {
        isDragging = true
        onDrag(true)
        if fineKey {
            drag.fraction = travel.fraction(of: value)
        } else {
            value = travel.value(at: drag.fraction)
        }
    }

    /// The gesture ended, or SwiftUI cancelled it (`gestureIsLive` fell back to false).
    private func gestureEnded() {
        let closes = drag.edit.gestureEnded()
        // Released while a typed value is landing: `typingLanded()` finishes the drag.
        if !drag.edit.isWaitingForTyping { isDragging = false }
        if closes { onDrag(false) }
        // Clear `didDrag` on the next run-loop turn so any tap firing on release is ignored
        // while subsequent clicks still work normally.
        DispatchQueue.main.async { drag.didDrag = false }
    }

    private func resetToDefault() {
        guard let defaultValue, SliderTravel.isModified(value, from: defaultValue) else { return }
        if let onReset {
            onReset()
        } else {
            onDrag(true)
            value = defaultValue
            onDrag(false)
        }
    }

    /// Ends the drag whatever state it is in (the row went away, or the pointer was released
    /// while a typed value was landing).
    private func endDrag() {
        isDragging = false
        if drag.edit.viewWentAway() { onDrag(false) }
    }
}
