import AppKit
import simd
import SwiftUI

/// Which shelf is open in the left-hand Studio Drawer. Viewing choice: not saved in scene files.
nonisolated enum StudioBrowserTab: String, CaseIterable, Sendable {
    case presets
    case forms
    case vary

    var name: String {
        switch self {
        case .presets: "Presets"
        case .forms: "Forms"
        case .vary: "Vary"
        }
    }
}

/// Unified, resizable left-hand Studio Drawer combining visual discovery tools beside the live
/// canvas: **Presets** (Museum Specimens, Macros & Environments, and Your Presets), **Forms**
/// (all 12 Platonic symmetries), and **Vary** (live docked 3×3 Variations grid).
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

    /// Scene used as the Studio Drawer's base while an Inspector slider drag is active.
    /// `live` is an autoclosure so reading `state.scene` is skipped completely while dragging,
    /// avoiding 60–120 Hz SwiftUI invalidation of all Presets and Forms tiles.
    static func formsBaseScene(live: @autoclosure () -> SceneModel,
                               frozen: SceneModel?,
                               isEditingDrag: Bool) -> SceneModel {
        if isEditingDrag, let frozen { return frozen }
        return live()
    }

    /// True when `scene` matches `preset` in every non-camera setting, so orbiting or zooming an
    /// active preset keeps its highlight while any shape, material, light, lens, or post edit clears it.
    static func presetMatches(_ preset: SceneModel, scene: SceneModel) -> Bool {
        var compared = scene
        compared.camera = preset.camera
        return compared == preset
    }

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

    /// Computes the remembered `studioDrawerWidth` after releasing a resize drag. On `Vary`,
    /// releasing at the `varyIdealWidth` floor preserves a narrower remembered width so switching
    /// back to `Presets` or `Forms` returns to the user's preferred width.
    static func updatedUserWidth(afterDragTo proposed: CGFloat, currentUserWidth: CGFloat,
                                 tab: StudioBrowserTab, isCompactWindow: Bool) -> CGFloat {
        let allowed = dragWidthRange(tab: tab, isCompactWindow: isCompactWindow)
        let clamped = proposed.clamped(to: allowed)
        if tab == .vary && clamped <= varyIdealWidth && currentUserWidth < varyIdealWidth {
            return currentUserWidth.clamped(to: widthRange)
        }
        return clamped.clamped(to: widthRange)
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
                        }
                    }
                    .padding(10)
                    .frame(width: shownWidth, alignment: .leading)
                }
                .frame(width: shownWidth)
            }
            .frame(width: shownWidth)
            .clipped()
            .background(.bar)

            resizeHandle
        }
        .onChange(of: dragTranslationWidth == nil) { _, ended in
            if ended { dragStartWidth = nil }
            syncResizeCursor()
        }
        .onDisappear {
            isHoveringResizeHandle = false
            dragStartWidth = nil
            if isShowingResizeCursor {
                isShowingResizeCursor = false
                NSCursor.pop()
            }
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
                    Text(tab.name)
                        .lineLimit(1)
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
                .accessibilityLabel(tab.name)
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
                                state.studioDrawerWidth = Self.updatedUserWidth(
                                    afterDragTo: start + value.translation.width,
                                    currentUserWidth: state.studioDrawerWidth,
                                    tab: state.studioBrowserTab,
                                    isCompactWindow: state.isCompactWindow
                                )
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
        let currentScene = Self.formsBaseScene(live: state.scene, frozen: state.dragStartScene,
                                               isEditingDrag: state.isEditingDrag)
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
                        presetTile(preset, isUserPreset: false,
                                   isActive: Self.presetMatches(preset.scene, scene: currentScene))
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
                        presetTile(preset, isUserPreset: false,
                                   isActive: Self.presetMatches(preset.scene, scene: currentScene))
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
                        presetTile(preset, isUserPreset: true,
                                   isActive: Self.presetMatches(preset.scene, scene: currentScene))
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

    private func presetTile(_ preset: Preset, isUserPreset: Bool, isActive: Bool) -> some View {
        PresetTile(state: state, preset: preset, isUserPreset: isUserPreset, isActive: isActive)
    }

    // MARK: Forms (Platonic symmetries)

    /// Renders all 12 Platonic symmetry × center-place shapes using the current scene's colors,
    /// lighting, and camera, debounced so inspector slider drags never churn thumbnails.
    @ViewBuilder private var formsContent: some View {
        let baseScene = Self.formsBaseScene(live: state.scene, frozen: state.dragStartScene,
                                            isEditingDrag: state.isEditingDrag)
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
            .accessibilityLabel("\(symmetry.name): \(label)")
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
            Text(label)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(isCurrent ? .primary : .secondary)
        }
        .help("Apply \(symmetry.name) symmetry (\(place.name): \(label)), keeping your current colors, light, and camera.")
    }
}

/// One preset card in the Studio Drawer's Presets tab. Keeps hover state local so hovering reveals
/// the Mixer `B` badge without invalidating sibling cards, and highlights the active preset.
private struct PresetTile: View {
    let state: AppState
    let preset: Preset
    let isUserPreset: Bool
    let isActive: Bool

    @State private var isHovering = false

    var body: some View {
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
                            .strokeBorder(
                                isActive ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(isHovering ? 0.28 : 0.12)),
                                lineWidth: isActive ? 2 : 1
                            )
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Load preset \(preset.name)")
            .accessibilityAddTraits(isActive ? .isSelected : [])
            .overlay(alignment: .topTrailing) {
                Button("B") {
                    FileMenu.afterEditing {
                        state.fillMixerB(named: preset.name, from: preset.scene, actionName: "Put Preset in B")
                        state.showsMixer = true
                    }
                }
                .font(.system(size: 10, weight: .semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2.5)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.primary.opacity(0.18), lineWidth: 0.5))
                .buttonStyle(.plain)
                .padding(4)
                .opacity(isHovering ? 1 : 0)
                .allowsHitTesting(isHovering)
                .animation(.easeOut(duration: 0.14), value: isHovering)
                .help("Put \(preset.name) into Mixer B.")
                .accessibilityLabel("Put \(preset.name) in Mixer B")
            }
            Text(preset.name)
                .font(.caption.weight(isActive ? .semibold : .regular))
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(isActive ? .primary : .secondary)
        }
        .contentShape(.rect)
        .onHover { isHovering = $0 }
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
        .help(isUserPreset
              ? "Load \(preset.name). Hover and click B to load into Mixer B, or right-click to rename or delete."
              : "Load \(preset.name). Hover and click B to load into Mixer B instead.")
    }
}
