import SwiftUI

/// The top and bottom of the inspector: the row of tabs, and the "Only Animated" footer. The
/// sections between them are in `Inspector+Name.swift`.
extension Inspector {
    /// One row of six tabs, each a symbol above its name, sharing the panel's width evenly
    /// (step 68c; UI-010 and UI-011 of the inspector review); ⌥⌘1–6 in the View menu do the same.
    /// A red dot beside a tab's symbol means some of its settings change in the clip (step 40b).
    func tabBar(animatedTabs: Set<InspectorTab>) -> some View {
        HStack(spacing: 2) {
            ForEach(InspectorTab.allCases, id: \.self) { tab in
                let isSelected = state.workspace.inspectorTab == tab
                let animated = animatedTabs.contains(tab)
                ControlButton("\(tab.name) tab", value: isSelected ? "selected" : nil,
                              action: { state.workspace.inspectorTab = tab }) {
                    VStack(spacing: 2) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 13))
                            .frame(height: 16)
                            // Beside the symbol, outside its frame, so every symbol stays centered.
                            .overlay(alignment: .topTrailing) {
                                if animated {
                                    Circle()
                                        .fill(.red)
                                        .frame(width: 5, height: 5)
                                        .offset(x: 6, y: -1)
                                }
                            }
                        // Six names share 280 points at the panel's narrowest: about 42 each.
                        Text(tab.name)
                            .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 6).fill(.primary.opacity(0.16))
                        }
                    }
                    .contentShape(.rect(cornerRadius: 6))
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
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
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
