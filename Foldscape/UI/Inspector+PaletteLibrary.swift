import AppKit
import SwiftUI

/// The Color tab's inline Palette Library section (step 70-1; replaces the old `Palettes…`
/// popover): a collapsible 3 × 8 grid of all 24 curated 3D-native Oklab palettes (Essentials +
/// five mood families), with Harmonize, From Photo… and the Colors Only switch (step 70c) in the
/// header (leaving room for Step 70d's My Palettes row), active-palette outline and checkmark,
/// keyboard arrow stepping after clicking a tile, and a live hover name strip below without
/// restarting the render on hover.
extension Inspector {
    var paletteLibrarySection: some View {
        let material = state.scene.material
        return InspectorSection(
            title: "Palette Library",
            isExpanded: $showsPaletteLibrary,
            status: GradientSet.matching(material)?.name
        ) {
            PaletteLibraryView(
                material: material,
                coloursOnly: state.workspace.appliesColoursOnly,
                coloursOnlySwitch: checkbox(
                    "Colors only", isOn: state.workspace.appliesColoursOnly,
                    help: "On: a palette, Harmonize or a photo replaces the colors alone. Stop glow, the color source, the curve and the Roughness and Metal drivers stay as they are, and the stops stay in place when the palette has as many. Off: a palette also sets or clears them.",
                    set: { state.workspace.appliesColoursOnly = $0 }),
                onApplySet: { applyGradientSet($0) },
                onHarmonize: { applyHarmonizedGradient() },
                onFromPhoto: { pickPhotoForPalette() }
            )
        }
    }
}

/// Isolated subview for the Palette Library grid and hover strip so hover-state updates redraw
/// only this view and never invalidate the rest of `Inspector` or restart rendering.
struct PaletteLibraryView<ColoursOnlySwitch: View>: View {
    let material: Material
    /// Colors Only is on: a tile then changes colors alone, so no tile says what else it sets.
    let coloursOnly: Bool
    /// Made by `Inspector.checkbox`, the one place a checkbox is made.
    let coloursOnlySwitch: ColoursOnlySwitch
    let onApplySet: (GradientSet) -> Void
    let onHarmonize: () -> Void
    let onFromPhoto: () -> Void

    static var columns: Int { 3 }

    @State private var hoveredSet: GradientSet?
    @State private var lastClickedIndex: Int?
    @FocusState private var gridFocused: Bool

    private var gridColumns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 4), count: Self.columns) }

    var body: some View {
        let activeSet = GradientSet.matching(material)
        VStack(alignment: .leading, spacing: 6) {
            // Header: Harmonize and From Photo…, then Colors Only on a line of its own (the three
            // don't fit one row at the panel's narrowest), leaving room for Step 70d's My Palettes
            // row directly below.
            HStack(spacing: 6) {
                ControlButton("Harmonize", systemImage: "sparkles") {
                    FileMenu.afterEditing {
                        lastClickedIndex = nil
                        gridFocused = false
                        onHarmonize()
                    }
                }
                .help("Generate a new 3D-safe harmonious Oklab palette.")

                ControlButton("From Photo…", systemImage: "photo") {
                    FileMenu.afterEditing {
                        lastClickedIndex = nil
                        gridFocused = false
                        onFromPhoto()
                    }
                }
                .help("Choose an image file to extract an Oklab-balanced 3D palette.")

                Spacer(minLength: 0)
            }
            .controlSize(.small)

            coloursOnlySwitch
                // Outside a labelled row a checkbox would take the inspector's row style
                // itself, its title right-aligned in the label column (as `foldSwitch`).
                .toggleStyle(.checkbox)
                .labeledContentStyle(.automatic)
                .controlSize(.small)

            // 3 × 8 grid of all 24 built-in palettes in family order.
            LazyVGrid(columns: gridColumns, spacing: 4) {
                ForEach(Array(GradientSet.all.enumerated()), id: \.element.name) { index, set in
                    paletteTile(set, index: index, isSelected: activeSet == set)
                }
            }
            .focusable()
            .focusEffectDisabled()
            .focused($gridFocused)
            .onKeyPress(phases: .down) { press in
                handleArrowKey(press, activeSet: activeSet)
            }

            // Fixed-height name strip under the grid: reads full name, family, and any extra
            // effects on hover (or for the active palette) without applying or shifting layout.
            nameStrip(for: hoveredSet ?? activeSet)
        }
    }

    private func paletteTile(_ set: GradientSet, index: Int, isSelected: Bool) -> some View {
        ControlButton(set.name, value: isSelected ? "selected" : nil, action: {
            FileMenu.afterEditing {
                lastClickedIndex = index
                gridFocused = true
                onApplySet(set)
            }
        }) {
            VStack(alignment: .leading, spacing: 3) {
                GradientStrip(colours: set.colours, height: 14, slices: 32)
                    .overlay(alignment: .topTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white, Color.accentColor)
                                .shadow(color: .black.opacity(0.65), radius: 1)
                                .padding(2)
                        }
                    }
                    .overlay(alignment: .topLeading) {
                        if !coloursOnly, set.hasEmission || set.hasMetallicVeins {
                            HStack(spacing: 2) {
                                if set.hasEmission {
                                    Image(systemName: "sun.max.fill")
                                }
                                if set.hasMetallicVeins {
                                    Image(systemName: "sparkle")
                                }
                            }
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 3)
                            .padding(.vertical, 1)
                            .background(.black.opacity(0.55), in: .capsule)
                            .padding(2)
                        }
                    }
                Text(set.name)
                    .font(.caption2.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(.primary.opacity(isSelected ? 0.12 : 0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(
                        isSelected ? AnyShapeStyle(.tint.opacity(0.85)) : AnyShapeStyle(.primary.opacity(0.10)),
                        lineWidth: isSelected ? 1.5 : 0.75
                    )
            )
            .contentShape(.rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering {
                hoveredSet = set
            } else if hoveredSet == set {
                hoveredSet = nil
            }
        }
        .help(tileHelp(for: set))
        .accessibilityLabel(set.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func tileHelp(for set: GradientSet) -> String {
        if let extras = extras(of: set) {
            return "\(set.name) (\(set.mood.name)). \(extras)."
        }
        return "\(set.name) (\(set.mood.name)). Click to apply; use arrow keys to step through neighbors."
    }

    /// What else a click on `set` would set: nothing while Colors Only is on.
    private func extras(of set: GradientSet) -> String? {
        coloursOnly ? nil : set.extrasSummary
    }

    private func nameStrip(for set: GradientSet?) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            if let set {
                HStack(spacing: 4) {
                    Text(set.name)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("· \(set.mood.name)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(extras(of: set) ?? "Click a tile, then use arrow keys to step")
                    .font(.caption2)
                    .foregroundStyle(extras(of: set) != nil ? .secondary : .tertiary)
                    .lineLimit(1)
            } else {
                Text("Custom palette")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("Hover to inspect · Click to apply")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(.primary.opacity(0.04), in: .rect(cornerRadius: 5))
    }

    private func handleArrowKey(_ press: KeyPress, activeSet: GradientSet?) -> KeyPress.Result {
        guard press.modifiers.isEmpty, !FileMenu.isTyping else { return .ignored }
        let delta: Int? = switch press.key {
        case .leftArrow: -1
        case .rightArrow: 1
        case .upArrow: -Self.columns
        case .downArrow: Self.columns
        default: nil
        }
        guard let delta else { return .ignored }
        let current = activeSet.flatMap { GradientSet.all.firstIndex(of: $0) } ?? lastClickedIndex
        guard let current else { return .ignored }
        guard let next = GradientSet.neighborIndex(from: current, by: delta) else { return .handled }
        lastClickedIndex = next
        onApplySet(GradientSet.all[next])
        return .handled
    }
}
