import AppKit
import SwiftUI

/// The Color tab's inline Palette Library section (step 70-1; replaces the old `Palettes…`
/// popover): Harmonize, From Photo…, the Colors Only switch (step 70c) and the My Palettes menu
/// in the header; the user's saved palettes (My Palettes, step 70d) in rows of their own; then a
/// 3 × 8 grid of all 24 curated 3D-native Oklab palettes (Essentials + five mood families).
/// Active-palette outline and checkmark, keyboard arrow stepping after clicking a tile, and a
/// live hover name strip below without restarting the render on hover.
extension Inspector {
    var paletteLibrarySection: some View {
        let material = state.scene.material
        let saved = state.palettes.palettes
        return InspectorSection(
            title: "Palette Library",
            isExpanded: $showsPaletteLibrary,
            status: (saved.first { material.matchesGradient($0) }?.name) ?? GradientSet.matching(material)?.name
        ) {
            PaletteLibraryView(
                material: material,
                coloursOnly: state.workspace.appliesColoursOnly,
                coloursOnlySwitch: checkbox(
                    "Colors only", isOn: state.workspace.appliesColoursOnly,
                    help: "On: a palette, Harmonize or a photo replaces the colors alone. Stop glow, the color source, the curve and the Material Mask stay as they are, and the stops stay in place when the palette has as many. Off: a palette also sets or clears them.",
                    set: { state.workspace.appliesColoursOnly = $0 }),
                onApplySet: { applyGradientSet($0) },
                onHarmonize: { applyHarmonizedGradient() },
                onFromPhoto: { pickPhotoForPalette() },
                saved: saved,
                onApplySaved: { applySavedPalette($0) },
                savedActions: SavedPaletteActions(
                    save: { saveCurrentPalette() },
                    rename: { renameSavedPalette($0) },
                    replace: { replaceSavedPalette($0) },
                    delete: { deleteSavedPalette($0) },
                    showFolder: { showPalettesFolder() })
            )
        }
    }
}

/// What the My Palettes menu and a saved tile's right-click menu do; each takes a palette's name.
struct SavedPaletteActions {
    var save: () -> Void
    var rename: (String) -> Void
    var replace: (String) -> Void
    var delete: (String) -> Void
    var showFolder: () -> Void
}

/// One tile of the library: a built-in palette or one the user saved.
enum LibraryPalette: Equatable {
    case builtIn(GradientSet)
    case saved(SavedPalette)

    /// The saved palettes' heading, their menu's name and their section to the control channel.
    static let savedTitle = "My Palettes"

    var name: String {
        switch self {
        case .builtIn(let set): set.name
        case .saved(let palette): palette.name
        }
    }

    /// The family a built-in palette belongs to; a saved one's is the row it sits in.
    var family: String {
        switch self {
        case .builtIn(let set): set.mood.name
        case .saved: Self.savedTitle
        }
    }

    var hasEmission: Bool {
        switch self {
        case .builtIn(let set): set.hasEmission
        case .saved(let palette): palette.hasEmission
        }
    }

    var hasMetallicVeins: Bool {
        if case .builtIn(let set) = self { set.hasMetallicVeins } else { false }
    }

    /// What else a click sets beyond the colors, for the name strip.
    var extrasSummary: String? {
        switch self {
        case .builtIn(let set): set.extrasSummary
        case .saved(let palette): palette.hasEmission ? "Also sets glow" : nil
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
    /// The user's saved palettes, in the order shown.
    var saved: [SavedPalette] = []
    var onApplySaved: (SavedPalette) -> Void = { _ in }
    /// Nil leaves the My Palettes menu and the tiles' right-click menu out.
    var savedActions: SavedPaletteActions?

    static var columns: Int { 3 }

    @State private var hovered: LibraryPalette?
    /// The last tile clicked or stepped to, counted over the saved palettes then the built-in ones.
    @State private var lastClickedIndex: Int?
    @FocusState private var gridFocused: Bool

    private var gridColumns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 4), count: Self.columns) }

    /// Every tile in order: the saved palettes, then the built-in ones.
    private var tiles: [LibraryPalette] {
        saved.map(LibraryPalette.saved) + GradientSet.all.map(LibraryPalette.builtIn)
    }

    private func isActive(_ tile: LibraryPalette) -> Bool {
        switch tile {
        case .builtIn(let set): material.matchesGradient(set)
        case .saved(let palette): material.matchesGradient(palette)
        }
    }

    var body: some View {
        let tiles = tiles
        let activeIndexes = tiles.indices.filter { isActive(tiles[$0]) }
        VStack(alignment: .leading, spacing: 6) {
            // Header: Harmonize and From Photo…, then Colors Only and the My Palettes menu on a
            // line of their own (they don't all fit one row at the panel's narrowest).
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

            HStack(spacing: 6) {
                coloursOnlySwitch
                    // Outside a labelled row a checkbox would take the inspector's row style
                    // itself, its title right-aligned in the label column (as `foldSwitch`).
                    .toggleStyle(.checkbox)
                    .labeledContentStyle(.automatic)
                Spacer(minLength: 0)
                if let savedActions {
                    savedMenu(savedActions)
                }
            }
            .controlSize(.small)

            // Both grids are one keyboard focus, so the arrows step from one into the other.
            VStack(alignment: .leading, spacing: 6) {
                if !saved.isEmpty {
                    Text(LibraryPalette.savedTitle)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: gridColumns, spacing: 4) {
                        ForEach(Array(saved.enumerated()), id: \.element.name) { index, palette in
                            paletteTile(.saved(palette), index: index, isSelected: activeIndexes.contains(index))
                        }
                    }
                    // A saved palette may carry a built-in one's name: the control channel
                    // tells them apart by section ("My Palettes/Carmine").
                    .environment(\.controlSection, LibraryPalette.savedTitle)
                    Text("Built In")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                // 3 × 8 grid of all 24 built-in palettes in family order.
                LazyVGrid(columns: gridColumns, spacing: 4) {
                    ForEach(Array(GradientSet.all.enumerated()), id: \.element.name) { offset, set in
                        let index = saved.count + offset
                        paletteTile(.builtIn(set), index: index, isSelected: activeIndexes.contains(index))
                    }
                }
            }
            .focusable()
            .focusEffectDisabled()
            .focused($gridFocused)
            .onKeyPress(phases: .down) { press in
                handleArrowKey(press, tiles: tiles, activeIndexes: activeIndexes)
            }
            // A palette saved, renamed or deleted moves the tiles after it.
            .onChange(of: saved.map(\.name)) { lastClickedIndex = nil }
            // A tile that goes away under the pointer (deleted, renamed, saved over) never says
            // the pointer left it: its old name stayed in the strip below until another tile
            // was hovered. A hovered tile that is still there stays.
            .onChange(of: saved) {
                if let hovered, !tiles.contains(hovered) { self.hovered = nil }
            }

            // Fixed-height name strip under the grid: reads full name, family, and any extra
            // effects on hover (or for the active palette) without applying or shifting layout.
            nameStrip(for: hovered ?? activeIndexes.first.map { tiles[$0] })
        }
    }

    /// Save, and each saved palette's Rename, Replace and Move to Trash. A menu and not only a
    /// right-click, so a script can reach them too (`ControlMenu` registers its items).
    private func savedMenu(_ actions: SavedPaletteActions) -> some View {
        var items: [ControlMenu.Item] = [
            .option(ControlOption(title: "Save Current Gradient…") { FileMenu.afterEditing { actions.save() } }),
        ]
        if !saved.isEmpty {
            items.append(.divider)
            items += saved.map { palette in
                .submenu(palette.name, savedEdits(of: palette.name, actions).map { edit in
                    ControlOption(title: edit.title) { FileMenu.afterEditing { edit.action() } }
                })
            }
        }
        items.append(.divider)
        items.append(.option(ControlOption(title: "Show Palettes Folder") { FileMenu.afterEditing { actions.showFolder() } }))
        return ControlMenu(name: LibraryPalette.savedTitle, title: LibraryPalette.savedTitle, items: items)
            .fixedSize()
            .help("Save the current gradient as a palette of your own to reuse in other scenes, or rename, replace or delete one you saved.")
    }

    /// What can be done to one saved palette, for the menu and for its tile's right-click.
    private func savedEdits(of name: String, _ actions: SavedPaletteActions) -> [(title: String, action: () -> Void)] {
        [
            ("Rename…", { actions.rename(name) }),
            ("Replace with Current Gradient…", { actions.replace(name) }),
            ("Move to Trash…", { actions.delete(name) }),
        ]
    }

    private func apply(_ tile: LibraryPalette) {
        switch tile {
        case .builtIn(let set): onApplySet(set)
        case .saved(let palette): onApplySaved(palette)
        }
    }

    private func paletteTile(_ tile: LibraryPalette, index: Int, isSelected: Bool) -> some View {
        ControlButton(tile.name, value: isSelected ? "selected" : nil, action: {
            FileMenu.afterEditing {
                lastClickedIndex = index
                gridFocused = true
                apply(tile)
            }
        }) {
            VStack(alignment: .leading, spacing: 3) {
                strip(for: tile)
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
                        if !coloursOnly, tile.hasEmission || tile.hasMetallicVeins {
                            HStack(spacing: 2) {
                                if tile.hasEmission {
                                    Image(systemName: "sun.max.fill")
                                }
                                if tile.hasMetallicVeins {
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
                Text(tile.name)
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
                hovered = tile
            } else if hovered == tile {
                hovered = nil
            }
        }
        .help(tileHelp(for: tile))
        .accessibilityLabel(tile.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .contextMenu {
            if case .saved(let palette) = tile, let savedActions {
                let edits = savedEdits(of: palette.name, savedActions)
                ForEach(edits.indices, id: \.self) { index in
                    ControlButton(edits[index].title) { FileMenu.afterEditing { edits[index].action() } }
                }
                Divider()
                ControlButton("Show Palettes Folder") { FileMenu.afterEditing { savedActions.showFolder() } }
            }
        }
    }

    /// A built-in palette's colors spaced evenly; a saved one as it was saved, stops and curve.
    @ViewBuilder
    private func strip(for tile: LibraryPalette) -> some View {
        switch tile {
        case .builtIn(let set): GradientStrip(colours: set.colours, slices: 32)
        case .saved(let palette): GradientStrip(material: palette.material)
        }
    }

    private func tileHelp(for tile: LibraryPalette) -> String {
        if let extras = extras(of: tile) {
            return "\(tile.name) (\(tile.family)). \(extras)."
        }
        if case .saved = tile {
            return "\(tile.name) (\(tile.family)). Click to apply; right-click to rename, replace or delete."
        }
        return "\(tile.name) (\(tile.family)). Click to apply; use arrow keys to step through neighbors."
    }

    /// What else a click on `tile` would set: nothing while Colors Only is on.
    private func extras(of tile: LibraryPalette) -> String? {
        coloursOnly ? nil : tile.extrasSummary
    }

    private func nameStrip(for tile: LibraryPalette?) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            if let tile {
                HStack(spacing: 4) {
                    Text(tile.name)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("· \(tile.family)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(extras(of: tile) ?? "Click a tile, then use arrow keys to step")
                    .font(.caption2)
                    .foregroundStyle(extras(of: tile) != nil ? .secondary : .tertiary)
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

    private func handleArrowKey(_ press: KeyPress, tiles: [LibraryPalette], activeIndexes: [Int]) -> KeyPress.Result {
        guard press.modifiers.holdNoKey, !FileMenu.isTyping else { return .ignored }
        let delta: Int? = switch press.key {
        case .leftArrow: -1
        case .rightArrow: 1
        case .upArrow: -Self.columns
        case .downArrow: Self.columns
        default: nil
        }
        guard let delta else { return .ignored }
        // A saved copy of a built-in palette lights two tiles: step from the one clicked.
        let clicked = lastClickedIndex.flatMap { tiles.indices.contains($0) ? $0 : nil }
        let current = clicked.flatMap { activeIndexes.contains($0) ? $0 : nil } ?? activeIndexes.first ?? clicked
        guard let current else { return .ignored }
        guard let next = GradientSet.neighborIndex(from: current, by: delta, savedCount: saved.count,
                                                   columns: Self.columns) else { return .handled }
        lastClickedIndex = next
        apply(tiles[next])
        return .handled
    }
}

nonisolated extension EventModifiers {
    /// Whether a key press came with none of the keys a person holds down (⌘, ⌥, ⌃, ⇧). Not
    /// `isEmpty`: an arrow key always carries the numeric-pad and function flags, so a test for
    /// no modifiers at all turned every arrow press away and the Palette Library's arrows
    /// never stepped.
    var holdNoKey: Bool { isDisjoint(with: [.command, .option, .control, .shift]) }
}
