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
    /// False inside a `SliderRow`, which registers the number itself (`ControlRegister`).
    var registers = true

    @State private var text = ""
    /// What the box showed when the user last had it untouched; any difference is their typing.
    @State private var untouchedText = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(label, text: $text)
            .labelsHidden()
            .multilineTextAlignment(.trailing)
            .focused($isFocused)
            // Return also ends editing. While a box is being edited, Edit → Undo steps back
            // through its typing rather than the scene's changes.
            .onSubmit { isFocused = false }
            .onChange(of: isFocused) { if isFocused { selectAllAfterClick() } else { commit() } }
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
            MainActor.assumeIsolated { (NSApp.keyWindow?.firstResponder as? NSText)?.selectAll(nil) }
        }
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
