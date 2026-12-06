import SwiftUI

/// The inspector's marks on a row or a section heading (step 38c): a soft tint behind it while the
/// selected key changes what it shows, and a red dot in the margin on its left when that changes
/// somewhere in the clip (Ableton Live's mark for an automated control). The row names what it
/// shows with `SettingName` paths (`.marked("camera.yaw")`); the marks come down from `Inspector`
/// through the environment, so a row needs nothing passed in.
///
/// `InspectorMarkTests` reads the paths from the source: each must name a saved value, and every
/// value with an inspector row must be on one.
struct SettingMark: ViewModifier {
    let paths: [String]
    @Environment(\.settingMarks) private var marks

    @Environment(\.filtersInspector) private var filters

    func body(content: Content) -> some View {
        let changed = SettingMarks.covers(marks.changed, any: paths)
        let animated = SettingMarks.covers(marks.animated, any: paths)
        // With "only animated" on (step 40b) a row that doesn't change in the clip goes; one that
        // does shows, and so do the rows inside it, unless marked themselves (a light's block).
        if !filters || animated {
            marked(content, changed: changed, animated: animated)
                .environment(\.hidesUnmarkedRows, false)
        }
    }

    private func marked(_ content: Content, changed: Bool, animated: Bool) -> some View {
        content
            .background {
                if changed {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.accentColor.opacity(0.18))
                        .padding(.horizontal, -4)
                        .padding(.vertical, -2)
                }
            }
            .overlay(alignment: .leading) {
                if animated {
                    // In the panel's left margin, clear of the row's own label or bar.
                    Circle()
                        .fill(.red)
                        .frame(width: 6, height: 6)
                        .offset(x: -10)
                        .help("Changes during the clip.")
                        .accessibilityLabel("Animated")
                }
            }
    }
}

extension View {
    /// Marks this inspector row by what it shows: `paths` in `SettingName`'s form, a list item's
    /// index written out ("lights[1].brightness"), one axis of a vector as an index
    /// ("placement.position[0]"), a whole group by its start ("material.planeFinishes").
    func marked(_ paths: String...) -> some View {
        modifier(SettingMark(paths: paths))
    }

    func marked(_ paths: [String]) -> some View {
        modifier(SettingMark(paths: paths))
    }
}

extension EnvironmentValues {
    /// What the inspector marks, worked out once per redraw by `Inspector`.
    @Entry var settingMarks = SettingMarks()
    /// The inspector shows only what changes in the clip (`AppState.filtersInspector`, step 40b).
    @Entry var filtersInspector = false
    /// While filtering, a row not inside a marked view (a note, a button row) is hidden
    /// (`InspectorRow`); a marked view that shows turns this off for what it holds.
    @Entry var hidesUnmarkedRows = false
}
