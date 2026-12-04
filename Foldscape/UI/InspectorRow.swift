import SwiftUI

/// Xcode's inspector rows: the label right-aligned in a fixed left column (wrapping onto two lines
/// when long, "Chromatic / aberration"), the control in the rest of the width. Applied to every
/// `LabeledContent` in the inspector.
///
/// Why not `.formStyle(.columns)`: its label column is as wide as the longest label, so one long
/// label pushed the controls past the edge of a 320-point panel.
struct InspectorRow: LabeledContentStyle {
    static let labelWidth: CGFloat = 92

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.label
                .multilineTextAlignment(.trailing)
                .frame(width: Self.labelWidth, alignment: .trailing)
            configuration.content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension View {
    /// A tooltip when there is one. Without one, nothing is applied: an empty `.help("")` would
    /// hide a tooltip set around the row (the Placement section's covers its rows).
    @ViewBuilder func help(ifAny text: String?) -> some View {
        if let text { help(text) } else { self }
    }
}
