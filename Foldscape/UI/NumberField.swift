import SwiftUI

/// A box for typing an exact number. The value is sent only on Return or when the box loses
/// focus, and only if the user typed something.
///
/// Why not SwiftUI's own number field (`TextField(value:format:)`): it sends every keystroke,
/// so typing "0.6" drew the shape at 0 first and left three undo steps (1 → 0 → 0.6). And while
/// it has focus it stops showing outside changes (a slider, a scroll dolly, undo), then writes
/// its stale number back when focus leaves. Here the box edits plain text: outside changes
/// replace the text until the user starts typing, and the text is parsed only at the end.
struct NumberField: View {
    let label: String
    @Binding var value: Double
    var format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...3))
    /// False inside a `SliderRow` or a `ScrubField`, which register the number themselves
    /// (`ControlRegister`).
    var registers = true
    var alignment = TextAlignment.trailing
    /// The owner's own focus, when it has to start the typing itself or know that it is on (a
    /// `ScrubField`, where a click on the tile opens the box). Nil: the box keeps its own.
    var focus: FocusState<Bool>.Binding? = nil
    /// With it, the box takes the keys of a number tile (`ScrubField`): Up and Down send any
    /// typed number, then call this with the presses to move by (10 with Shift, 0.1 with
    /// Option, negative for Down); Escape drops what was typed and ends the typing.
    var onNudge: ((Double) -> Void)? = nil

    /// How a number followed by `unit` shows in a row or a tile: up to 2 decimals for degrees
    /// ("°"), up to 3 for anything else.
    static func format(unit: String) -> FloatingPointFormatStyle<Double> {
        .number.precision(.fractionLength(unit == "°" ? 0...2 : 0...3))
    }

    @State private var text = ""
    /// What the box showed when the user last had it untouched; any difference is their typing.
    @State private var untouchedText = ""
    @FocusState private var ownFocus: Bool

    var body: some View {
        let focus = focus ?? $ownFocus
        let isFocused = focus.wrappedValue
        TextField(label, text: $text)
            .labelsHidden()
            .multilineTextAlignment(alignment)
            .focused(focus)
            // Return also ends editing. While a box is being edited, Edit → Undo steps back
            // through its typing rather than the scene's changes.
            .onSubmit { focus.wrappedValue = false }
            .onChange(of: isFocused) { if isFocused { selectAllAfterClick() } else { commit() } }
            .onKeyPress(keys: [.upArrow, .downArrow, .escape]) { press in
                guard let onNudge else { return .ignored }
                if press.key == .escape {
                    show(value)
                    focus.wrappedValue = false
                    return .handled
                }
                commit()
                let presses = press.modifiers.contains(.shift) ? 10 : press.modifiers.contains(.option) ? 0.1 : 1
                // A turn later, as `FileMenu.afterEditing` waits: in this turn the binding
                // still reads the value from before a typed number was sent, and the nudge
                // would start from that. Then once more for SwiftUI to put the new number in
                // the box: selected again, so the next digit typed still replaces it.
                DispatchQueue.main.async {
                    onNudge(press.key == .upArrow ? presses : -presses)
                    DispatchQueue.main.async { Self.selectAll() }
                }
                return .handled
            }
            .onAppear { show(value) }
            .onChange(of: value) { if text == untouchedText { show(value) } }
            .modifier(Registered(label: registers ? label : nil, value: $value))
    }

    /// A click into the box selects the whole value, as Tab does, so typing replaces it.
    /// The click's own mouse-up would put the cursor back, and AppKit tracks the mouse in the
    /// event-tracking run-loop mode; a block queued for the default mode runs only after that,
    /// so the selection stays. A second click in a box that has focus places the cursor as usual.
    private func selectAllAfterClick() {
        RunLoop.main.perform(inModes: [.default]) {
            MainActor.assumeIsolated { Self.selectAll() }
        }
    }

    private static func selectAll() {
        (NSApp.keyWindow?.firstResponder as? NSText)?.selectAll(nil)
    }

    /// A box on its own (a light's angles, the camera's target) is a number to the control
    /// channel, set as a typed value is: through the binding, after any other box has sent its own.
    private struct Registered: ViewModifier {
        let label: String?
        @Binding var value: Double

        func body(content: Content) -> some View {
            if let label {
                content.control(label, .number(value: value, set: { [$value] number in
                    FileMenu.afterEditing { $value.wrappedValue = number }
                }))
            } else {
                content
            }
        }
    }

    private func show(_ number: Double) {
        text = number.formatted(format)
        untouchedText = text
    }

    /// Sends the typed number, if any and if it parses; then shows the value as the owner
    /// kept it (it may have clamped it, or rejected nonsense by leaving it unchanged).
    private func commit() {
        if text != untouchedText, let typed = try? format.parseStrategy.parse(text), typed.isFinite {
            value = typed
        }
        show(value)
    }
}
