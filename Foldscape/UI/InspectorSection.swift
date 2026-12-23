import SwiftUI

/// Inline enable toggle shown in the header of an optional section (`4D Slice`, `Box & Sphere`,
/// `Fog`, `Ground`). Toggling runs through `FileMenu.afterEditing`; turning on expands the
/// section and turning off collapses it cleanly.
struct SectionSwitch {
    let isOn: Bool
    let help: String
    /// Optional `SettingName` path for a single-boolean section toggle (`fog.isShown`, etc.) so
    /// Timeline marks highlight the header switch and `InspectorMarkTests` tracks it.
    let mark: String?
    let set: (Bool) -> Void

    init(isOn: Bool, help: String, mark: String? = nil, set: @escaping (Bool) -> Void) {
        self.isOn = isOn
        self.help = help
        self.mark = mark
        self.set = set
    }
}

/// One inspector section in the Xcode style: a thin line, a plain bold heading that opens and
/// closes it (with an optional collapsed status pill, inline enable switch, track key arrows, and
/// Reset link on the right), then its rows. Open/closed is a viewing choice the caller keeps
/// (remembered across launches, see `Inspector`).
struct InspectorSection<Content: View>: View {
    let title: String
    @Binding var isExpanded: Bool
    var reset: (() -> Void)?
    /// Short monochrome pill shown on the collapsed header when active or non-default.
    var status: String? = nil
    /// Optional inline enable switch on the header (`4D Slice`, `Box & Sphere`, `Fog`, `Ground`).
    var enable: SectionSwitch? = nil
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
    /// Tracks an explicit header switch click so sync switches expand immediately and async ones
    /// (Ground's lowest-point probe) expand only once `enable.isOn` actually transitions, never
    /// flashing the OFF placeholder or auto-expanding on preset loads/undo.
    @State private var pendingSwitchExpansion: Bool? = nil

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
                    ControlButton("\(title) section", value: open ? "open" : "closed", action: {
                        FileMenu.afterEditing {
                            pendingSwitchExpansion = nil
                            isExpanded.toggle()
                        }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(open ? 90 : 0))
                                .frame(width: 10)
                                .accessibilityHidden(true)
                            Text(title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(open || enable?.isOn == true ? .primary : .secondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 1)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help(filters ? "Showing only what changes in the clip" : open ? "Hide \(title)" : "Show \(title)")
                    .accessibilityValue(open ? "Expanded" : "Collapsed")
                    .disabled(filters)
                    if let status, !open, !filters {
                        Text(status)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(.primary.opacity(0.08), in: .capsule)
                            .allowsHitTesting(false)
                    }
                    Spacer(minLength: 4)
                    if let track { SectionKeys(track: track, state: state) }
                    // Not while filtering or when an optional section is switched off.
                    if let reset, open, !filters, enable?.isOn ?? true {
                        // Like every inspector button: a half-typed number is sent first, so it
                        // can't land on top of the reset (`FileMenu.afterEditing`).
                        ControlButton("Reset") { FileMenu.afterEditing { reset() } }
                            .buttonStyle(.plain)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .help("Reset \(title) settings to defaults.")
                    }
                    if let enable {
                        headerSwitch(enable)
                    }
                }
                .marked(marks)
            }
            if open {
                content()
                    .padding(.bottom, 6)
            }
        }
        // The section's own header controls and its rows are named "<title>/…".
        .environment(\.controlSection, title)
        .onChange(of: enable?.isOn) { _, isOn in
            guard let target = pendingSwitchExpansion, let isOn else { return }
            if isOn == target {
                pendingSwitchExpansion = nil
                if !filters {
                    isExpanded = target
                }
            }
        }
        .onDisappear {
            pendingSwitchExpansion = nil
        }
    }

    private func headerSwitch(_ enable: SectionSwitch) -> some View {
        let changed = enable.mark.map { SettingMarks.covers(settingMarks.changed, any: [$0]) } ?? false
        return ControlButton("Enable \(title)", isOn: enable.isOn,
                             action: { FileMenu.afterEditing { toggleHeader(enable) } }) {
            ZStack(alignment: enable.isOn ? .trailing : .leading) {
                Capsule()
                    .fill(enable.isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.16)))
                    .overlay(
                        Capsule()
                            .strokeBorder(changed && !enable.isOn ? AnyShapeStyle(.tint)
                                          : AnyShapeStyle(.primary.opacity(enable.isOn ? 0 : 0.14)),
                                          lineWidth: changed && !enable.isOn ? 1.5 : 0.75)
                    )
                Circle()
                    .fill(.white.opacity(enable.isOn ? 0.95 : 0.80))
                    .frame(width: 10, height: 10)
                    .padding(2)
            }
            .frame(width: 24, height: 14)
            .overlay {
                if changed && enable.isOn {
                    // Outer contrasting ring so a selected-key highlight stays visible when ON.
                    Capsule()
                        .strokeBorder(.primary.opacity(0.75), lineWidth: 1.25)
                        .padding(-2)
                }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help(enable.help)
        .accessibilityLabel("Enable \(title)")
        .accessibilityValue(enable.isOn ? "On" : "Off")
    }

    private func toggleHeader(_ enable: SectionSwitch) {
        let next = !enable.isOn
        pendingSwitchExpansion = next
        enable.set(next)
    }
}

/// Collapsible sub-group inside an `InspectorSection` (Light Angles, Camera Coordinates, Finish
/// Advanced, Fold Planes' Mirror planes). Collapsed by default with an optional right-aligned
/// summary; auto-opens whenever any of `animatedPaths` changes in the clip, and reveals animated
/// rows directly when Show Only Animated Settings is active without overwriting `isExpanded`.
struct InspectorDisclosure<Content: View>: View {
    let title: String
    var summary: String? = nil
    let animatedPaths: [String]
    @Binding var isExpanded: Bool
    let help: String
    @ViewBuilder let content: () -> Content

    @Environment(\.settingMarks) private var marks
    @Environment(\.filtersInspector) private var filters

    static func shouldExpand(userExpanded: Bool, filtersInspector: Bool, anyAnimated: Bool) -> Bool {
        anyAnimated || (!filtersInspector && userExpanded)
    }

    var body: some View {
        let anyAnimated = SettingMarks.covers(marks.animated, any: animatedPaths)
        let open = Self.shouldExpand(userExpanded: isExpanded, filtersInspector: filters, anyAnimated: anyAnimated)
        if filters {
            if open {
                content()
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                ControlButton("\(title) group", value: open ? "open" : "closed",
                              action: { FileMenu.afterEditing { isExpanded.toggle() } }) {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(open ? 90 : 0))
                            .frame(width: 10)
                            .accessibilityHidden(true)
                        Text(title)
                            .font(.callout.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if let summary, !summary.isEmpty {
                            Text(summary)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 2)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(anyAnimated)
                .help(anyAnimated ? "\(title) stays open while its settings change in the clip." : help)
                .accessibilityValue(open ? "Expanded" : "Collapsed")

                if open {
                    content()
                }
            }
        }
    }
}
