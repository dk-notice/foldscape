import SwiftUI

/// A box for typing an exact number. The value is only sent on Return or when the box loses
/// focus, never while typing: SwiftUI's own number field sends every keystroke, so typing
/// "0.6" would draw the shape at 0 first and leave three undo steps (1 → 0 → 0.6).
struct NumberField: View {
    let label: String
    @Binding var value: Double
    var format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...3))

    /// What the box shows: the typed number while editing, otherwise a copy of `value`.
    @State private var draft = 0.0
    @FocusState private var isTyping: Bool

    var body: some View {
        TextField(label, value: $draft, format: format)
            .labelsHidden()
            .multilineTextAlignment(.trailing)
            .focused($isTyping)
            // Return also ends editing. While a box is being edited, Edit → Undo steps back
            // through its typing rather than the scene's changes.
            .onSubmit { isTyping = false }
            .onChange(of: isTyping) { if !isTyping { commit() } }
            .onAppear { draft = value }
            // Follow outside changes (a slider, undo) unless the user is mid-edit.
            .onChange(of: value) { if !isTyping { draft = value } }
    }

    private func commit() {
        if draft != value { value = draft }
        draft = value  // the owner may have clamped it
    }
}
