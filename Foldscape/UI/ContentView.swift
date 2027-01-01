import AppKit
import SwiftUI

/// Everything inside the main window: the left Studio Drawer, the Metal viewport with its floating
/// HUD overlays, the collapsible bottom Pins, Mixer, and Timeline bars, the right-hand Inspector,
/// and the decluttered Darkroom toolbar.
struct ContentView: View {
    @Bindable var state: AppState
    @Environment(\.undoManager) private var undoManager

    private var hasTopRenderStrip: Bool {
        state.finalRender != nil || state.finalRenderOutcome != nil
            || state.videoRender != nil || state.videoRenderOutcome != nil
    }

    var body: some View {
        HStack(spacing: 0) {
            if state.workspace.showsStudioBrowser {
                StudioBrowser(state: state)
            }
            VStack(spacing: 0) {
                // The HUD below is laid over the whole room, matte included, not over the picture:
                // in a narrow upright frame its pills would crowd each other.
                PictureFrame(viewport: state.viewport) { MetalViewport(state: state) }
                    // Single bottom HUD row prevents the status pill and Mix/Pin pills from ever
                    // colliding on compact windows (e.g. 900×650). Hidden in Clean Canvas (Tab).
                    .overlay(alignment: .bottom) {
                        if !state.workspace.isCleanCanvas {
                            HStack(alignment: .bottom, spacing: 8) {
                                DebugViewKey(view: state.viewport.debugView, progress: state.viewport.renderProgress,
                                             compact: state.workspace.isCompactWindow)
                                Spacer(minLength: 4)
                                MixLabel(state: state, compact: state.workspace.isCompactWindow)
                                PinSnapshotPill(state: state)
                                    .fixedSize()
                            }
                            .padding(10)
                        }
                    }
                    // Floating thumbnail preview card above the timeline strip when hovering a key.
                    .overlay {
                        if let preview = state.timelineView.hoveredKey {
                            KeyThumbnailPreviewCard(state: state, preview: preview)
                        }
                    }
                    // Subtle colored hairline border when Move is Light or Fractal.
                    .overlay {
                        ViewportModeBorder(moveTarget: state.viewport.moveTarget)
                    }
                    // Render strips stack above the Move + Camera Slots pills so they never collide.
                    .overlay(alignment: .top) {
                        VStack(spacing: 6) {
                            FinalRenderStrip(state: state)
                            VideoRenderStrip(state: state)
                            VStack(spacing: 6) {
                                if !state.workspace.isCleanCanvas {
                                    HStack(spacing: 8) {
                                        MoveTargetPill(state: state)
                                        CameraSlotsPill(state: state)
                                    }
                                }
                                CustomCameraBanner(state: state)
                                SoloBanner(state: state)
                                ViewportNoticeBanner(message: state.viewport.notice)
                            }
                            .padding(.top, hasTopRenderStrip ? 0 : 10)
                        }
                        .animation(.easeOut(duration: 0.18), value: state.viewport.notice)
                        .animation(.easeOut(duration: 0.18), value: state.usesCustomCamera)
                        // The stored choice, not `soloName`: that reads the scene, and this view would
                        // then be worked out again at every step of a scrub made while a Solo is on.
                        .animation(.easeOut(duration: 0.18), value: state.viewport.soloedSource)
                    }
                // Collapsible bottom strips: Pins (auto-opens on Pin), Mixer, and Timeline.
                if state.workspace.showsPinsStrip {
                    Divider()
                    PinsStrip(state: state)
                }
                if state.workspace.showsMixer {
                    Divider()
                    MixerStrip(state: state)
                }
                if state.workspace.showsTimeline {
                    Divider()
                    TimelineRow(state: state)
                        .background(.bar)
                }
            }
            if state.workspace.showsInspector {
                Inspector(state: state)
                    // Its `@AppStorage` (which sections are open) is kept in the launch's own
                    // preferences: without this a `--control` run wrote the user's. On the
                    // inspector, not the window's whole content: there a `--control` launch
                    // opened no window (seen 2026-12-26).
                    .defaultAppStorage(state.userDefaults)
            }
        }
        .frame(minWidth: 400, minHeight: 300)
        .toolbar { toolbar }
        // The open file's name ("Untitled" until saved), its icon and the unsaved-changes dot,
        // like any Mac document window.
        .navigationTitle(state.displayName)
        .background(DocumentWindowState(state: state))
        .preferredColorScheme(state.workspace.windowAppearance.colorScheme)
        // Presets and palettes may have been added or deleted in Finder (Show Presets Folder,
        // Show Palettes Folder).
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.studio.reloadUserPresets()
            state.palettes.reload()
        }
        .sheet(isPresented: $state.showsFinalRenderDialog) {
            FinalRenderDialog(state: state)
                .preferredColorScheme(state.workspace.windowAppearance.colorScheme)
        }
        .sheet(isPresented: $state.showsVideoRenderDialog) {
            VideoRenderDialog(state: state)
                .preferredColorScheme(state.workspace.windowAppearance.colorScheme)
        }
        // While a final render or video runs the close button is greyed out (⌘W too); quitting asks
        // instead (AppDelegate). Otherwise a close goes through Quit (`CloseGuard`).
        .windowDismissBehavior(state.isRendering ? .disabled : .automatic)
        .onChange(of: undoManager, initial: true) { state.undoManager = undoManager }
    }

    // MARK: Toolbar

    /// Decluttered Darkroom toolbar: four distinct independent panel toggles (Studio, Mix, Edit,
    /// Animate), collapsed Viewport Quality popover, Render button, History popover, and Shortcuts popover.
    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            HStack(spacing: 6) {
                toolbarPanelPill("Studio", isOn: Bindable(state.workspace).showsStudioBrowser,
                                 help: "Show or hide the left Studio Drawer (Presets, Forms, Vary; ⌥⌘B).")
                toolbarPanelPill("Mix", isOn: Bindable(state.workspace).showsMixer,
                                 help: "Show or hide the A/B Mixer bar (⌥⌘M).")
                toolbarPanelPill("Edit", isOn: Bindable(state.workspace).showsInspector,
                                 help: "Show or hide the right-hand Inspector (⌃⌘I).")
                toolbarPanelPill("Animate", isOn: Bindable(state.workspace).showsTimeline,
                                 help: "Show or hide the Timeline strip (⌃⌘T).")
            }
            .fixedSize()
        }
        .sharedBackgroundVisibility(.hidden)

        ToolbarItem(placement: .primaryAction) {
            let qualityLabel = ViewportQualityPopover.summary(
                view: state.viewport.debugView,
                samples: state.viewport.sampleTarget,
                denoise: state.viewport.denoise
            )
            Button {
                state.workspace.showsViewportQuality.toggle()
            } label: {
                HStack(spacing: 4) {
                    ZStack {
                        // Reserve steady width across every sample/debug label so macOS NSToolbar
                        // never truncates or shifts the pill.
                        ForEach(Self.qualityPillTemplates, id: \.self) { Text($0).hidden() }
                        Text(qualityLabel)
                    }
                    .font(.system(.callout, design: .monospaced).weight(.medium))
                    .monospacedDigit()
                    .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 6)
            }
            .popover(isPresented: Bindable(state.workspace).showsViewportQuality, arrowEdge: .bottom) {
                ViewportQualityPopover(state: state)
            }
            .help("Viewport Quality: debug view, sample target, aspect ratio, composition guides, preview resolution, target fps, MetalFX Denoise, and HDR Highlights.")
            .accessibilityLabel("Viewport Quality")
            .accessibilityValue(qualityLabel)
        }

        ToolbarSpacer(.fixed, placement: .primaryAction)

        ToolbarItemGroup(placement: .primaryAction) {
            Button { FileMenu.afterEditing { state.showsFinalRenderDialog = true } } label: {
                Label("Render…", systemImage: "camera.aperture")
            }
            .disabled(state.isRendering)
            .help("Render Final Image… (⌘R)")

            Button { state.workspace.showsUndoHistory.toggle() } label: {
                Label("Undo History", systemImage: "clock.arrow.circlepath")
            }
            .popover(isPresented: Bindable(state.workspace).showsUndoHistory, arrowEdge: .bottom) {
                UndoHistoryPopover(state: state)
            }
            .help("Show undo history to jump back to any state in one click (⌥⌘Z).")

            Button { state.workspace.showsShortcuts.toggle() } label: {
                Label("Shortcuts & Gestures", systemImage: "questionmark.circle")
            }
            .popover(isPresented: Bindable(state.workspace).showsShortcuts, arrowEdge: .bottom) {
                ShortcutsPopover()
                    .preferredColorScheme(state.workspace.windowAppearance.colorScheme)
            }
            .help("Show keyboard shortcuts and viewport gestures (⌘/)")
        }
    }

    private func toolbarPanelPill(_ title: String, isOn: Binding<Bool>, help: String) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.callout.weight(isOn.wrappedValue ? .semibold : .medium))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(isOn.wrappedValue ? .primary : .secondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(.primary.opacity(isOn.wrappedValue ? 0.18 : 0.05))
                )
                .overlay(
                    Capsule().strokeBorder(.primary.opacity(isOn.wrappedValue ? 0.28 : 0.12), lineWidth: 1)
                )
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
        .help(help)
    }

    /// Every possible width extreme for the Viewport Quality pill (all debug view names plus the
    /// widest shaded summary), so `NSToolbar` allocates steady width from launch.
    private static let qualityPillTemplates: [String] =
        DebugView.allCases.map(\.name) + ["\(ViewportState.sampleTargetChoices.max() ?? 1024) · Denoise"]
}

/// The window's unsaved dot, file icon, explicit Darkroom/System appearance, and outer-window
/// compact-width tracking, read in this small view's own body: working out `hasUnsavedChanges`
/// compares whole scenes and timelines, and read in `ContentView` every scene edit would rebuild
/// the whole window's view.
private struct DocumentWindowState: View {
    let state: AppState

    var body: some View {
        DocumentWindow(
            isEdited: state.hasUnsavedChanges,
            url: state.fileURL,
            appearance: state.workspace.windowAppearance,
            onWidthChange: { width in
                state.workspace.setCompactWindow(width < WorkspaceMode.compactSidePanelThreshold)
            },
            onWindow: { window in
                if state.mainWindow !== window { state.mainWindow = window }
            }
        )
    }
}
