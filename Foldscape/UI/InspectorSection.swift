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
    @Environment(AppState.self) private var state
    @Environment(\.settingMarks) private var settingMarks
    @Environment(\.filtersInspector) private var filters

    /// The track its settings belong to, from its marks (`InspectorMarkTests` checks every
    /// section has one): its heading's ◀ ◆ ▶ step through that track's keys (step 40b).
    private var track: Track.Name? { Track.Name.holding(marks) }

    var body: some View {
        // With "only animated" on, a section with nothing animated goes, and one with something
        // animated shows open, whether or not it was closed (its open state is left as it was).
        if !filters || SettingMarks.covers(settingMarks.animated, any: marks) {
            section(open: filters || isExpanded)
        }
    }

    private func section(open: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                Divider()
                    .opacity(0.55)
                HStack(spacing: 6) {
                    Button { isExpanded.toggle() } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(open ? 90 : 0))
                                .frame(width: 10)
                                .accessibilityHidden(true)
                            Text(title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(open ? .primary : .secondary)
                        }
                        .padding(.vertical, 1)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help(filters ? "Showing only what changes in the clip" : open ? "Hide \(title)" : "Show \(title)")
                    .accessibilityValue(open ? "Expanded" : "Collapsed")
                    .disabled(filters)
                    Spacer()
                    if let track { SectionKeys(track: track, state: state) }
                    // Not while filtering: Reset would also reset the rows hidden.
                    if let reset, open, !filters {
                        // Like every inspector button: a half-typed number is sent first, so it
                        // can't land on top of the reset (`FileMenu.afterEditing`).
                        Button("Reset") { FileMenu.afterEditing { reset() } }
                            .buttonStyle(.plain)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .help("Reset \(title) settings to defaults.")
                    }
                }
                .marked(marks)
            }
            if open {
                content()
                    .padding(.bottom, 6)
            }
        }
    }
}
