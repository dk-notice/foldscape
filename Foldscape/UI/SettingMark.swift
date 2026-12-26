import SwiftUI

/// The inspector's marks on a row or a section heading: a soft tint behind it while the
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
    /// In a row of number tiles (`ScrubFieldRow`) the marks keep inside the tile.
    @Environment(\.marksInsideTile) private var insideTile

    func body(content: Content) -> some View {
        let changed = SettingMarks.covers(marks.changed, any: paths)
        let animated = SettingMarks.covers(marks.animated, any: paths)
        // With "only animated" on, a row that doesn't change in the clip goes; one that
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
                        .padding(.horizontal, insideTile ? -2 : -4)
                        .padding(.vertical, -2)
                }
            }
            .overlay(alignment: insideTile ? .topTrailing : .leading) {
                if animated {
                    // In the panel's left margin, clear of the row's own label or bar; on a
                    // tile, in its top right corner, clear of its name and number.
                    Circle()
                        .fill(.red)
                        .frame(width: 6, height: 6)
                        .offset(x: insideTile ? -5 : -10, y: insideTile ? 5 : 0)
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

    /// Marks one axis of a vector: `vector` is its `SettingName` path, given at the call as a
    /// `mark:` literal. The index is joined on here, not in a section file, where
    /// `InspectorMarkTests` would read the interpolated tag as one that covers every indexed value.
    func marked(axis index: Int, of vector: String) -> some View {
        marked("\(vector)[\(index)]")
    }

    /// Shows this container or heading under "Only Animated" only when at least one of `paths`
    /// changes in the clip, without drawing a timeline dot or tint (the controls inside draw
    /// their own marks).
    func shownWhenAnimated(_ paths: [String]) -> some View {
        modifier(ShownWhenAnimated(paths: paths))
    }
}

private struct ShownWhenAnimated: ViewModifier {
    let paths: [String]
    @Environment(\.settingMarks) private var marks
    @Environment(\.filtersInspector) private var filters

    func body(content: Content) -> some View {
        if !filters || SettingMarks.covers(marks.animated, any: paths) {
            content
        }
    }
}

extension EnvironmentValues {
    /// What the inspector marks, worked out once per redraw by `Inspector`.
    @Entry var settingMarks = SettingMarks()
    /// The inspector shows only what changes in the clip (`AppState.filtersInspector`).
    @Entry var filtersInspector = false
    /// While filtering, a row not inside a marked view (a note, a button row) is hidden
    /// (`InspectorRow`); a marked view that shows turns this off for what it holds.
    @Entry var hidesUnmarkedRows = false
}
