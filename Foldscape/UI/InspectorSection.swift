import SwiftUI

/// One inspector section in the Xcode style: a thin line, a plain bold heading that opens and
/// closes it (with a Reset link on the right), then its rows. Open/closed is a viewing choice the
/// caller keeps (remembered across launches, see `Inspector`).
struct InspectorSection<Content: View>: View {
    let title: String
    @Binding var isExpanded: Bool
    var reset: (() -> Void)?
    /// What the section holds, as `SettingName` paths or their starts (`SettingMark`): its
    /// heading carries the marks of everything in it, open or closed, so a mark on a hidden row
    /// (a closed section, another light, a coloring not shown) still shows (step 38c).
    var marks: [String] = []
    /// Built only while open: a closed section's rows (Symmetry's matching, every plane's
    /// readout) aren't worked out on each redraw.
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                Divider()
                HStack {
                    Button { isExpanded.toggle() } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                                .frame(width: 10)
                                .accessibilityHidden(true)
                            Text(title).font(.headline)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help(isExpanded ? "Hide \(title)" : "Show \(title)")
                    .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
                    Spacer()
                    if let reset, isExpanded {
                        // Like every inspector button: a half-typed number is sent first, so it
                        // can't land on top of the reset (`FileMenu.afterEditing`).
                        Button("Reset") { FileMenu.afterEditing { reset() } }
                            .buttonStyle(.link)
                            .font(.callout)
                    }
                }
                .marked(marks)
            }
            if isExpanded {
                content()
                    .padding(.bottom, 6)
            }
        }
    }
}
