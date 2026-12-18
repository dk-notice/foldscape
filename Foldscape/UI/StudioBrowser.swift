import AppKit
import simd
import SwiftUI

/// Which shelf is open in the left-hand Studio Drawer. Viewing choice: not saved in scene files.
enum StudioBrowserTab: String, CaseIterable {
    case presets
    case forms
    case vary
    case pins

    var name: String {
        switch self {
        case .presets: "Presets"
        case .forms: "Forms"
        case .vary: "Vary"
        case .pins: "Pins"
        }
    }
}

/// Unified, resizable left-hand Studio Drawer combining all visual discovery tools beside the
/// live canvas: **Presets** (Museum Specimens, Macros & Environments, and Your Presets),
/// **Forms** (all 12 Platonic symmetries), **Vary** (live docked 3×3 Variations grid), and
/// **Pins** (session snapshot bookmarks).
struct StudioBrowser: View {
    @Bindable var state: AppState

    static let defaultWidth: CGFloat = 256
    static let varyIdealWidth: CGFloat = 336
    static let compactMaxWidth: CGFloat = 340
    static let widthRange: ClosedRange<CGFloat> = 220...480

    /// Live drag state kept out of `@Observable` `AppState` so resizing never triggers window-wide
    /// invalidations per pixel. Using `@GestureState` guarantees cancelled drags reset cleanly.
    @GestureState private var dragTranslationWidth: CGFloat?
    @State private var dragStartWidth: CGFloat?
    @State private var isHoveringResizeHandle = false
    @State private var isShowingResizeCursor = false

    /// Effective drawer width for a given remembered user width, active tab, and compact state.
    /// Automatically widens comfortably on `Vary` unless the user already dragged wider.
    static func effectiveWidth(userWidth: CGFloat, tab: StudioBrowserTab, isCompactWindow: Bool) -> CGFloat {
        let base = userWidth.clamped(to: widthRange)
        let desired = tab == .vary ? max(base, varyIdealWidth) : base
        return isCompactWindow ? min(desired, compactMaxWidth) : desired
    }

    /// Allowed width range for an interactive resize drag on the current tab and window size.
    /// On `Vary`, prevents dragging below the `varyIdealWidth` floor so release never snaps back.
    static func dragWidthRange(tab: StudioBrowserTab, isCompactWindow: Bool) -> ClosedRange<CGFloat> {
        let upper = isCompactWindow ? compactMaxWidth : widthRange.upperBound
        let lower = tab == .vary ? min(varyIdealWidth, upper) : widthRange.lowerBound
        return lower...upper
    }

    private var shownWidth: CGFloat {
        let settled = Self.effectiveWidth(
            userWidth: state.studioDrawerWidth,
            tab: state.studioBrowserTab,
            isCompactWindow: state.isCompactWindow
        )
        guard let delta = dragTranslationWidth else { return settled }
        let start = dragStartWidth ?? settled
        let allowed = Self.dragWidthRange(tab: state.studioBrowserTab, isCompactWindow: state.isCompactWindow)
        return (start + delta).clamped(to: allowed)
    }

    private var thumbnailColumns: [GridItem] {
        let count = shownWidth >= 360 ? 3 : 2
        return Array(repeating: GridItem(.flexible(minimum: 84), spacing: 8), count: count)
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                tabBar
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        switch state.studioBrowserTab {
                        case .presets:
                            presetsContent
                        case .forms:
                            formsContent
                        case .vary:
                            StudioVaryView(state: state)
                        case .pins:
                            StudioPinsView(state: state)
                        }
                    }
                    .padding(10)
                }
            }
            .frame(width: shownWidth)
            .background(.bar)

            resizeHandle
        }
        .onChange(of: dragTranslationWidth == nil) { _, ended in
            if ended { dragStartWidth = nil }
            syncResizeCursor()
        }
        .onDisappear {
            isHoveringResizeHandle = false
            syncResizeCursor()
        }
    }

    private func syncResizeCursor() {
        let wantsCursor = isHoveringResizeHandle || dragTranslationWidth != nil
        guard wantsCursor != isShowingResizeCursor else { return }
        isShowingResizeCursor = wantsCursor
        if wantsCursor {
            NSCursor.resizeLeftRight.push()
        } else {
            NSCursor.pop()
        }
    }

    // MARK: Tab bar

    private var tabBar: some View {
        HStack(spacing: 2) {
            ForEach(StudioBrowserTab.allCases, id: \.self) { tab in
                let isSelected = state.studioBrowserTab == tab
                Button {
                    state.studioBrowserTab = tab
                } label: {
                    HStack(spacing: 3) {
                        Text(tab.name)
                            .lineLimit(1)
                        if tab == .pins, !state.snapshots.isEmpty {
                            Text("\(state.snapshots.count)")
                                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                .padding(.horizontal, 4)
                                .padding(.vertical, 0.5)
                                .background(
                                    isSelected ? AnyShapeStyle(.tint.opacity(0.32)) : AnyShapeStyle(.primary.opacity(0.12)),
                                    in: .capsule
                                )
                        }
                    }
                    .font(.caption.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(.primary.opacity(0.16))
                        }
                    }
                    .contentShape(.rect(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab == .pins && !state.snapshots.isEmpty
                                    ? "\(tab.name) (\(state.snapshots.count))"
                                    : tab.name)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .help(tabHelp(tab))
            }
        }
        .padding(3)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 8))
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    private func tabHelp(_ tab: StudioBrowserTab) -> String {
        switch tab {
        case .presets: "Browse built-in and saved presets."
        case .forms: "Switch between all 12 Platonic symmetries while keeping colors, light, and camera."
        case .vary: "Explore a live 3×3 Variations grid beside the canvas (⌥⌘V)."
        case .pins: "View and reuse session-pinned visual snapshots (⌘B)."
        }
    }

    // MARK: Resize handle

    private var resizeHandle: some View {
        Divider()
            .overlay {
                Color.clear
                    .frame(width: 7)
                    .contentShape(.rect)
                    .onHover { hovering in
                        isHoveringResizeHandle = hovering
                        syncResizeCursor()
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .updating($dragTranslationWidth) { value, state, _ in
                                state = value.translation.width
                            }
                            .onChanged { _ in
                                if dragStartWidth == nil {
                                    dragStartWidth = Self.effectiveWidth(
                                        userWidth: state.studioDrawerWidth,
                                        tab: state.studioBrowserTab,
                                        isCompactWindow: state.isCompactWindow
                                    )
                                }
                                syncResizeCursor()
                            }
                            .onEnded { value in
                                let start = dragStartWidth ?? Self.effectiveWidth(
                                    userWidth: state.studioDrawerWidth,
                                    tab: state.studioBrowserTab,
                                    isCompactWindow: state.isCompactWindow
                                )
                                let allowed = Self.dragWidthRange(
                                    tab: state.studioBrowserTab,
                                    isCompactWindow: state.isCompactWindow
                                )
                                state.studioDrawerWidth = (start + value.translation.width).clamped(to: allowed)
                                dragStartWidth = nil
                                syncResizeCursor()
                            }
                    )
                    .onTapGesture(count: 2) {
                        state.studioDrawerWidth = Self.defaultWidth
                    }
                    .help("Drag to resize the Studio Drawer. Double-click to reset width.")
            }
    }

    // MARK: Presets

    @ViewBuilder private var presetsContent: some View {
        let specimens = state.builtInPresets.filter { PresetLibrary.museumSpecimenNames.contains($0.name) }
        let environments = state.builtInPresets.filter { !PresetLibrary.museumSpecimenNames.contains($0.name) }

        if !specimens.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Museum Specimens")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    saveCurrentPresetButton
                }
                LazyVGrid(columns: thumbnailColumns, spacing: 8) {
                    ForEach(specimens, id: \.name) { preset in
                        presetTile(preset, isUserPreset: false)
                    }
                }
            }
        }

        if !environments.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Macros & Environments")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if specimens.isEmpty { saveCurrentPresetButton }
                }
                LazyVGrid(columns: thumbnailColumns, spacing: 8) {
                    ForEach(environments, id: \.name) { preset in
                        presetTile(preset, isUserPreset: false)
                    }
                }
            }
        }

        if !state.userPresets.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Your Presets")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if specimens.isEmpty && environments.isEmpty { saveCurrentPresetButton }
                }
                LazyVGrid(columns: thumbnailColumns, spacing: 8) {
                    ForEach(state.userPresets, id: \.name) { preset in
                        presetTile(preset, isUserPreset: true)
                    }
                }
            }
        }
    }

    private var saveCurrentPresetButton: some View {
        Button("Save Current…", systemImage: "plus") {
            FileMenu.afterEditing {
                PresetsMenu.saveAsPreset(state: state, scene: state.shownScene.clamped())
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .controlSize(.small)
        .help("Save the current picture as a preset.")
    }

    private func presetTile(_ preset: Preset, isUserPreset: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                FileMenu.afterEditing {
                    state.load(preset.scene, from: nil, actionName: "Choose Preset")
                }
            } label: {
                SceneThumbnail(state: state, scene: preset.scene)
                    .clipShape(.rect(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(.primary.opacity(0.12), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .overlay(alignment: .topTrailing) {
                Button("B") {
                    FileMenu.afterEditing {
                        state.fillMixerB(named: preset.name, from: preset.scene, actionName: "Put Preset in B")
                        state.showsMixer = true
                    }
                }
                .font(.caption2.weight(.semibold))
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .padding(4)
                .help("Put \(preset.name) into Mixer B.")
                .accessibilityLabel("Put \(preset.name) in Mixer B")
            }
            .contextMenu {
                Button("Load Preset") {
                    FileMenu.afterEditing {
                        state.load(preset.scene, from: nil, actionName: "Choose Preset")
                    }
                }
                Button("Put in Mixer B") {
                    FileMenu.afterEditing {
                        state.fillMixerB(named: preset.name, from: preset.scene, actionName: "Put Preset in B")
                        state.showsMixer = true
                    }
                }
                if isUserPreset {
                    Divider()
                    Button("Rename…") {
                        FileMenu.afterEditing {
                            PresetsMenu.renameUserPreset(state: state, named: preset.name)
                        }
                    }
                    Button("Delete", role: .destructive) {
                        FileMenu.afterEditing {
                            PresetsMenu.deleteUserPreset(state: state, named: preset.name)
                        }
                    }
                }
            }
            Text(preset.name)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(.primary)
        }
        .help(isUserPreset
              ? "Load \(preset.name). Click B to load it into Mixer B, or right-click to rename or delete."
              : "Load \(preset.name). Click B to load it into Mixer B instead.")
    }

    // MARK: Forms (Platonic symmetries)

    /// Renders all 12 Platonic symmetry × center-place shapes using the current scene's colors,
    /// lighting, and camera, debounced so inspector slider drags never churn thumbnails.
    @ViewBuilder private var formsContent: some View {
        let baseScene = state.scene
        let activeSymmetry = Symmetry.matching(baseScene.fractal)
        // Order: Icosahedral, Octahedral, Tetrahedral (most sculptural first).
        let families: [Symmetry] = [.icosahedral, .octahedral, .tetrahedral]
        Text("Apply a Platonic symmetry while keeping your current colors, light, and camera.")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        ForEach(families, id: \.self) { symmetry in
            VStack(alignment: .leading, spacing: 6) {
                Text(symmetry.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: thumbnailColumns, spacing: 8) {
                    ForEach(Symmetry.CentrePlace.allCases, id: \.self) { place in
                        symmetryTile(symmetry: symmetry, place: place, baseScene: baseScene,
                                     isActiveFamily: activeSymmetry == symmetry)
                    }
                }
            }
        }
    }

    private func symmetryTile(symmetry: Symmetry, place: Symmetry.CentrePlace, baseScene: SceneModel,
                              isActiveFamily: Bool) -> some View {
        var preview = baseScene
        preview.fractal = baseScene.fractal.withSymmetry(symmetry, centreAt: place)
        let isCurrent = isActiveFamily && simd_distance(
            simd_normalize(baseScene.fractal.centre),
            symmetry.centreDirection(place)
        ) < 1e-3
        let label = symmetry.shapeName(place)
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                FileMenu.afterEditing {
                    state.applySymmetry(symmetry, centreAt: place)
                }
            } label: {
                SceneThumbnail(state: state, scene: preview, debounce: .milliseconds(250))
                    .clipShape(.rect(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.12)),
                                          lineWidth: isCurrent ? 2 : 1)
                    )
            }
            .buttonStyle(.plain)
            Text(label)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(isCurrent ? .primary : .secondary)
        }
        .help("Apply \(symmetry.name) symmetry (\(place.name): \(label)), keeping your current colors, light, and camera.")
    }
}
