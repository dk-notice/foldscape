import SwiftUI

/// The top and bottom of the inspector: the two rows of tabs, and the "Only Animated" footer. The
/// sections between them are in `Inspector+Name.swift`.
extension Inspector {
    /// Two rows of four tabs, each a symbol above its name, sharing the panel's width evenly
    /// (step 70a; one row of six in step 68c, UI-010 and UI-011 of the inspector review);
    /// ⌥⌘1–8 in the View menu do the same, in reading order. A red dot beside a tab's symbol
    /// means some of its settings change in the clip (step 40b).
    func tabBar(animatedTabs: Set<InspectorTab>) -> some View {
        let tabs = InspectorTab.allCases
        let rows = stride(from: 0, to: tabs.count, by: InspectorTab.perRow).map {
            Array(tabs[$0..<min($0 + InspectorTab.perRow, tabs.count)])
        }
        return VStack(spacing: 2) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(row, id: \.self) { tab in
                        tabButton(tab, animated: animatedTabs.contains(tab))
                    }
                }
            }
        }
        .padding(3)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 9))
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }

    private func tabButton(_ tab: InspectorTab, animated: Bool) -> some View {
        let isSelected = state.workspace.inspectorTab == tab
        // After a half-typed number is sent: the old tab's boxes go with the switch.
        return ControlButton("\(tab.name) tab", value: isSelected ? "selected" : nil,
                             action: { FileMenu.afterEditing { state.workspace.inspectorTab = tab } }) {
            VStack(spacing: 2) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 15))
                    .frame(height: 18)
                    // Beside the symbol, outside its frame, so every symbol stays centered.
                    .overlay(alignment: .topTrailing) {
                        if animated {
                            Circle()
                                .fill(.red)
                                .frame(width: 5, height: 5)
                                .offset(x: 6, y: -1)
                        }
                    }
                // Four names share 280 points at the panel's narrowest, about 63 each:
                // "Transform", the widest, fits at 11 points in the selected tab's weight.
                Text(tab.name)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .fixedSize()
            }
            .foregroundStyle(isSelected ? .primary : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 6).fill(.primary.opacity(0.16))
                }
            }
            .contentShape(.rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .help("\(tab.name): \(tab.contents)" + (animated ? ". Some of it changes in the clip." : ""))
        .accessibilityLabel(tab.name)
        .accessibilityValue(animated ? "Animated" : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// "Only Animated" (step 40b, After Effects' U): only the rows that change in the clip. A
    /// footer under the sections, there only while something changes in the clip, so the tabs
    /// have the whole row (step 68c); View → Show Only Animated Settings does the same.
    var onlyAnimatedFooter: some View {
        let on = state.filtersInspector
        // After a half-typed number is sent: the filter may hide the box it is in.
        return ControlButton("Only Animated Settings", value: on ? "on" : "off",
                             action: { FileMenu.afterEditing { state.workspace.showsOnlyAnimated = !on } }) {
            HStack(spacing: 6) {
                Image(systemName: "line.3.horizontal.decrease.circle")
                    .symbolVariant(on ? .fill : .none)
                    .font(.system(size: 13))
                Text("Only Animated")
                    .font(.caption.weight(on ? .semibold : .medium))
                Spacer(minLength: 0)
            }
            .foregroundStyle(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background {
                if on {
                    RoundedRectangle(cornerRadius: 6).fill(.tint.opacity(0.16))
                }
            }
            .contentShape(.rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .help(on ? "Show every setting again." : "Show only the settings that change in the clip.")
        .accessibilityLabel("Only Animated Settings")
        .accessibilityValue(on ? "On" : "Off")
    }
}
