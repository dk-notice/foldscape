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
