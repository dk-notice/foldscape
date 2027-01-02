import AppKit
import SwiftUI

/// One number as a tile: its name, the number, and behind them a faint bar filled up to where
/// the value sits in its range (`SliderTravel`). Three fit across the narrowest inspector, where
/// a `SliderRow` takes a whole row. The scrubbable number field of step 68b; the idea of a number
/// that is both a drag handle and a text box is Blender's and Figma's.
///
/// - Drag sideways anywhere on the tile: the value moves from where it is, with no jump at the
///   press, the whole range in `SliderTravel.scrubDistance` points. Option: ten times finer.
///   From the press to the release the pointer is hidden and held where it was pressed, so
///   no screen edge stops a scrub, and it comes back in the same place (as in Blender).
/// - Click without moving: the number opens for typing, with the value selected. Tab reaches
///   it too. While typing, Up and Down nudge (Shift ×10, Option ÷10) and Escape cancels.
/// - Option-click: back to `defaultValue`.
///
/// `onDrag(true)` and `onDrag(false)` bracket each scrub, nudge and reset: one undo step each.
struct ScrubField: View {
    let label: String
    @Binding var value: Double
    /// The range a scrub covers and its curve and steps. The typing box may allow more.
    let travel: SliderTravel
    /// The tooltip, required like every row's (`InspectorHelpTests`).
    let help: String
    var format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...3))
    /// For the modified dot and Option-click. Nil: neither.
    var defaultValue: Double? = nil
    /// A reset of its own (an undo step named "Reset …"). Nil: `defaultValue` through `onDrag`.
    var onReset: (() -> Void)? = nil
    /// True where the default depends on other settings (Center's on the mirrors), so
    /// `defaultValue` may be out of date by the time an Option-click's reset runs: `onReset`
    /// is then called whatever the dot shows, and decides itself whether anything changes.
    var defaultFollowsScene = false
    var onDrag: (Bool) -> Void = { _ in }
    /// How far one point of a scrub moves the value, for a number too touchy at the usual
    /// share of its range (Center: its ±2 crossed in 200 points is 0.02 a point, and 0.025
    /// is already a visible change). Nil: the whole range in `SliderTravel.scrubDistance`.
    var scrubPerPoint: Double? = nil
    /// How far one arrow-key press moves the value. Nil: `SliderTravel.nudgeShare` of the bar.
    var nudgeAmount: Double? = nil
    /// A name shown in place of the number while it isn't being typed (Iterations 0: "Base
    /// shape"). Nil: the number.
    var valueName: String? = nil
    /// Shown after the number while it isn't being typed: "°" for an angle.
    var unit = ""
    /// False for a setting with no natural range (Placement's Position: how far is far depends
    /// on the scene), which then shows no fill and scrubs by `scrubPerPoint`, as Blender's
    /// plain number fields do. `travel` still gives the limits a scrub stops at.
    var showsBar = true
    /// False for a tile in a row that names it already (the Light Stack's brightness): the
    /// number alone, one line high. `label` is still its name to VoiceOver and the control channel.
    var showsLabel = true

    /// A press that moves less than this far sideways is a click.
    private static let clickSlop = 3.0

    @Environment(\.isEnabled) private var isEnabled
    /// Hover and drag highlights flip only on enter, exit, start and end, never per mouse
    /// movement (`docs/features/rendering.md`).
    @State private var isHovering = false
    @State private var isScrubbing = false
    @FocusState private var isTyping: Bool
    /// False again when SwiftUI cancels the gesture without `onEnded` (an app switch, an alert).
    @GestureState private var gestureIsLive = false
    /// The press in progress, out of SwiftUI's sight: only the value should redraw at mouse rate.
    @State private var press = Press()

    private final class Press {
        enum Phase { case idle, down, scrubbing }
        var phase = Phase.idle
        /// Counts presses, so a late cancel signal can tell its press from the next one.
        var serial = 0
        var edit = EditDrag()
        /// The place in the range, kept apart from the value: the value may snap to steps or
        /// be clamped by its owner, and the scrub must not stall on that.
        var fraction = 0.0
        var startFraction = 0.0
        var lastX = 0.0
        /// How far sideways the mouse has gone since the press, until that makes it a scrub.
        var travelled = 0.0
        /// Watches the mouse while the button is down (`watchMouse`).
        var monitor: Any?
        /// True while the pointer is held still and hidden.
        private(set) var holdsPointer = false

        /// Holds the pointer where it was pressed, hidden, from the press until the button
        /// comes up, so a scrub isn't stopped by the edge of the screen: a tile in the
        /// right-hand column has less room beside it than the 200 points a whole range takes.
        /// The mouse's movements still arrive (`NSEvent.deltaX`). Blender's number fields do
        /// the same (owner's reference, 2026-12-25). Not while the app is in the background
        /// (a scripted drag): the pointer is then someone else's.
        func holdPointer() {
            guard !holdsPointer, NSApp.isActive else { return }
            holdsPointer = true
            CGAssociateMouseAndMouseCursorPosition(0)
            NSCursor.hide()
        }

        /// Gives the pointer back and stops watching. Safe to call at every way a press ends.
        func letGo() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            guard holdsPointer else { return }
            holdsPointer = false
            CGAssociateMouseAndMouseCursorPosition(1)
            NSCursor.unhide()
        }
    }

    var body: some View {
        let isActive = isEnabled && (isHovering || isScrubbing || isTyping)
        VStack(alignment: .leading, spacing: 1) {
            if showsLabel {
                HStack(spacing: 4) {
                    Text(label).font(.caption).foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    if SliderTravel.isModified(value, from: defaultValue) {
                        Circle().fill(isActive ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.45)))
                            .frame(width: 4, height: 4)
                            .accessibilityLabel("Modified")
                    }
                }
            }
            NumberField(label: label, value: $value, format: format, registers: false,
                        alignment: .leading, focus: $isTyping, onNudge: nudge)
                .textFieldStyle(.plain)
                .monospacedDigit()
                // Under a name the box keeps its place with its number unseen, an ordinary
                // box still, to take the keyboard at a click or a Tab as any tile's does.
                .foregroundStyle(shownName == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.clear))
                .overlay(alignment: .leading) {
                    if let shownName {
                        Text(shownName).lineLimit(1).minimumScaleFactor(0.7)
                            .accessibilityHidden(true)
                    }
                }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, showsLabel ? 4 : 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { rangeFill(isActive: isActive) }
        .clipShape(.rect(cornerRadius: 5))
        .overlay {
            RoundedRectangle(cornerRadius: 5)
                .strokeBorder(isActive ? AnyShapeStyle(.tint.opacity(0.45)) : AnyShapeStyle(.primary.opacity(0.10)),
                              lineWidth: 0.75)
        }
        // Over the whole tile until the number is being typed in: then presses reach the box,
        // so a click places the cursor. Not on a tile that is off (Center at Scale 1).
        .overlay {
            if !isTyping, isEnabled {
                Color.clear.contentShape(.rect)
                    .gesture(scrubGesture)
                    .pointerStyle(.columnResize)
            }
        }
        .onHover { isHovering = $0 }
        .opacity(isEnabled ? 1 : 0.45)
        .onChange(of: gestureIsLive) { _, live in
            guard !live else { return }
            // A turn later: at an ordinary release `onEnded` has then run and left nothing to do.
            let serial = press.serial
            DispatchQueue.main.async { if press.serial == serial { pressEnded(clicked: false) } }
        }
        // A tile that goes away mid-scrub (its tab switched by a shortcut, its section closed)
        // gets no end of the gesture; without this the undo step would stay open.
        .onDisappear {
            isHovering = false
            press.phase = .idle
            endScrub()
        }
        // Another app came forward mid-scrub: its pointer must be free at once.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            press.letGo()
        }
        .help(help)
        // The control channel sets the number as a scrub does: one undo step.
        .control(label, .number(value: value, set: { [onDrag, $value] number in
            FileMenu.afterEditing {
                onDrag(true)
                $value.wrappedValue = number
                onDrag(false)
            }
        }))
    }

    /// What shows in place of the bare number while it isn't being typed: the value's name, or
    /// the number with its unit.
    private var shownName: String? {
        if isTyping { return nil }
        if let valueName { return valueName }
        return unit.isEmpty ? nil : value.formatted(format) + unit
    }

    /// The faint bar behind the name and number: from zero when the range goes both ways.
    /// A tile without a bar keeps the background alone.
    private func rangeFill(isActive: Bool) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let at = travel.fraction(of: value), start = travel.fillStart
            ZStack(alignment: .leading) {
                Rectangle().fill(.primary.opacity(0.07))
                if showsBar {
                    Rectangle().fill(isActive ? AnyShapeStyle(.tint.opacity(0.30)) : AnyShapeStyle(.primary.opacity(0.11)))
                        .frame(width: abs(at - start) * width)
                        .offset(x: min(at, start) * width)
                }
            }
        }
    }

    private var scrubGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($gestureIsLive) { _, live, _ in live = true }
            .onChanged { gesture in
                if press.phase == .idle {
                    press.phase = .down
                    press.serial += 1
                    press.travelled = 0
                    press.lastX = Double(NSApp.currentEvent?.locationInWindow.x ?? 0)
                    press.holdPointer()
                    watchMouse()
                }
                // A held pointer's location stands still, so this gesture sees no movement
                // and `watchMouse` starts the scrub. This line is for a pointer that isn't
                // held (the app in the background).
                if press.phase == .down, abs(gesture.translation.width) >= Self.clickSlop { startScrubbing() }
            }
            .onEnded { _ in pressEnded(clicked: true) }
    }

    /// The press has moved far enough sideways to be a scrub, not a click.
    private func startScrubbing() {
        press.phase = .scrubbing
        scrubMoved(by: 0)
    }

    /// Follows the mouse's own events from the press until the button comes up. A held pointer
    /// reports movement only as `deltaX`; any other drag as a changing location.
    private func watchMouse() {
        if let monitor = press.monitor { NSEvent.removeMonitor(monitor) }
        press.monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { [press] event in
            if event.type == .leftMouseUp {
                // Before SwiftUI's `onEnded`, and even if that never comes: the pointer is
                // never left held.
                press.letGo()
                return event
            }
            // The location when it moves; `deltaX` when the pointer is held, where the
            // location stands still. (Not `deltaX` first: a scripted drag's can lack its sign.)
            let x = Double(event.locationInWindow.x)
            let moved = x != press.lastX ? x - press.lastX : Double(event.deltaX)
            press.lastX = x
            switch press.phase {
            case .idle:
                break
            case .down:
                press.travelled += moved
                if abs(press.travelled) >= Self.clickSlop { startScrubbing() }
            case .scrubbing:
                scrubMoved(by: moved)
            }
            return event
        }
    }

    /// The pointer moved `points` sideways during a scrub (0 at its start).
    private func scrubMoved(by points: Double) {
        let movement = press.edit.moved(isTyping: FileMenu.isTyping, drops: DroppedEditDrags.count)
        // An undo with the button still down dropped this drag: the rest of it moves nothing.
        if movement == .dropped { return }
        if movement != .underway {
            press.fraction = travel.fraction(of: value)
            press.startFraction = press.fraction
        }
        switch movement {
        case .waitForTyping:
            // Another box's typed number lands first, as its own undo step.
            FileMenu.afterEditing {
                let after = press.edit.typingLanded(drops: DroppedEditDrags.count)
                guard after != .calledOff else { return }
                beginScrub()
                if after == .openThenEnd { endScrub() }
            }
            return
        case .open:
            beginScrub()
        case .underway, .dropped:
            break
        }
        let moved = SliderTravel.fraction(press.fraction, scrubbedBy: points,
                                          fineKey: NSEvent.modifierFlags.contains(.option),
                                          distance: scrubPerPoint.map(travel.scrubDistance) ?? SliderTravel.scrubDistance)
        guard moved != press.fraction else { return }
        press.fraction = moved
        if press.edit.isOpen { value = travel.value(at: moved) }
    }

    /// The undo step has just opened. What the pointer moved while a typed number was landing
    /// is applied now; an unmoved value is left as it is, even one outside the range. The
    /// typed number may have moved this tile's own value, so the scrub starts from the value
    /// as it is now (`SliderTravel.fraction(_:startedAt:landedAt:)`).
    private func beginScrub() {
        isScrubbing = true
        onDrag(true)
        let landed = travel.fraction(of: value)
        press.fraction = SliderTravel.fraction(press.fraction, startedAt: press.startFraction, landedAt: landed)
        press.startFraction = landed
        if press.fraction != press.startFraction { value = travel.value(at: press.fraction) }
    }

    /// The button came up (`clicked`), or SwiftUI cancelled the gesture.
    private func pressEnded(clicked: Bool) {
        press.letGo()
        let phase = press.phase
        press.phase = .idle
        switch phase {
        case .idle:
            break
        case .down:
            guard clicked else { return }
            if NSEvent.modifierFlags.contains(.option) {
                FileMenu.afterEditing { resetToDefault() }
            } else {
                isTyping = true
            }
        case .scrubbing:
            let closes = press.edit.gestureEnded()
            // Released while a typed number is landing: `typingLanded()` finishes the scrub.
            if !press.edit.isWaitingForTyping { isScrubbing = false }
            if closes { onDrag(false) }
        }
    }

    /// Ends the scrub whatever state it is in.
    private func endScrub() {
        press.letGo()
        isScrubbing = false
        if press.edit.viewWentAway() { onDrag(false) }
    }

    private func nudge(_ presses: Double) {
        let nudged = travel.nudged(value, by: presses, amount: nudgeAmount)
        guard nudged != value else { return }
        onDrag(true)
        value = nudged
        onDrag(false)
    }

    private func resetToDefault() {
        if defaultFollowsScene, let onReset { return onReset() }
        guard let defaultValue, SliderTravel.isModified(value, from: defaultValue) else { return }
        if let onReset {
            onReset()
        } else {
            onDrag(true)
            value = defaultValue
            onDrag(false)
        }
    }
}

/// A row of number tiles, sharing the width evenly. A tile's timeline marks are drawn inside
/// it here (`SettingMark`): the left margin, where a full row's red dot goes, belongs to the
/// first tile only. Pass `marks` so the row collapses completely under "Only Animated" when none
/// of its tiles change in the clip (avoiding empty stack gaps).
struct ScrubFieldRow<Content: View>: View {
    var marks: [String]? = nil
    @ViewBuilder let content: () -> Content
    @Environment(\.settingMarks) private var settingMarks
    @Environment(\.filtersInspector) private var filters

    var body: some View {
        if !filters || marks.map({ SettingMarks.covers(settingMarks.animated, any: $0) }) ?? true {
            HStack(spacing: 4, content: content)
                // No taller than its tallest tile wants: a tile that would take more (a
                // `controlTile`, which fills the height it is given) then matches the others.
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.marksInsideTile, true)
        }
    }
}

extension EnvironmentValues {
    /// Inside a `ScrubFieldRow`: a mark keeps within its own tile.
    @Entry var marksInsideTile = false
}
