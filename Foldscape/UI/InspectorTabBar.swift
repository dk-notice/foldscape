import SwiftUI

/// The top of the inspector: the tabs and the "Only Animated" switch. Step 68c's six tabs replace
/// this file alone; the sections under the tabs are in `Inspector+Name.swift`.
extension Inspector {
    /// Segmented Darkroom pill tab bar matching the left Studio Drawer (step 52c); ⌥⌘1–4 in the
    /// View menu do the same. A red dot marks tabs whose settings change in the clip (step 40b),
    /// with the "Only Animated" filter toggle beside the pill track.
    func tabBar(animatedTracks: Set<Track.Name>) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 2) {
                ForEach(InspectorTab.allCases, id: \.self) { tab in
                    let isSelected = state.workspace.inspectorTab == tab
                    let animated = !animatedTracks.isDisjoint(with: tab.tracks)
                    ControlButton("\(tab.name) tab", value: isSelected ? "selected" : nil,
                                  action: { state.workspace.inspectorTab = tab }) {
                        Text(tab.name)
                            .lineLimit(1)
                            .pillSegment(isSelected: isSelected)
                            .overlay(alignment: .topTrailing) {
                                if animated {
                                    Circle()
                                        .fill(.red)
                                        .frame(width: 5, height: 5)
                                        .padding(.top, 3)
                                        .padding(.trailing, 3)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .help("\(tab.name): \(tab.contents.lowercased())" + (animated ? ". Some of it changes in the clip." : ""))
                    .accessibilityLabel(tab.name)
                    .accessibilityValue(animated ? "Animated" : "")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(3)
            .background(.primary.opacity(0.06), in: .rect(cornerRadius: 8))
            animatedSwitch
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    /// "Only animated" (step 40b, After Effects' U): only the rows that change in the clip.
    /// Greyed out while nothing changes; View → Show Only Animated Settings does the same.
    private var animatedSwitch: some View {
        // Shown off while nothing changes, whatever the switch was left at.
        let on = state.filtersInspector
        // After a half-typed number is sent: the filter may hide the box it is in.
        return ControlButton("Only Animated Settings", value: on ? "on" : "off",
                             action: { FileMenu.afterEditing { state.workspace.showsOnlyAnimated = !on } }) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .symbolVariant(on ? .fill : .none)
                .font(.system(size: 14))
                .foregroundStyle(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .frame(width: 24, height: 24)
                .background {
                    if on {
                        RoundedRectangle(cornerRadius: 6).fill(.tint.opacity(0.16))
                    }
                }
                .contentShape(.rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .disabled(!state.timeline.animatesAnything)
        .help(on ? "Show every setting again." : "Show only the settings that change in the clip.")
        .accessibilityLabel("Only Animated Settings")
        .accessibilityValue(on ? "On" : "Off")
    }
}
