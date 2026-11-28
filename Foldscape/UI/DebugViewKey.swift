import SwiftUI

/// The current view's name and how to read its colours, in the bottom-left corner.
struct DebugViewKey: View {
    let view: DebugView

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(view.name).bold()
            Text(view.key).foregroundStyle(.secondary)
            if let footnote = view.footnote {
                Text(footnote).foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 11, design: .monospaced))
        .padding(8)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 6))
        .padding(10)
        .allowsHitTesting(false)  // drags over the key still reach the viewport
    }
}
