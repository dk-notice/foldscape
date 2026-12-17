import AppKit
import SwiftUI

/// Everything inside the main window: the left Studio panel, the Metal viewport with its floating
/// HUD overlays, the decoupled Mixer and Timeline bars below it, the right-hand Inspector, and the
/// decluttered Darkroom toolbar.
struct ContentView: View {
    @Bindable var state: AppState
    @Environment(\.undoManager) private var undoManager

    private var hasTopRenderStrip: Bool {
        state.finalRender != nil || state.finalRenderOutcome != nil
            || state.videoRender != nil || state.videoRenderOutcome != nil
    }

    var body: some View {
        HStack(spacing: 0) {
            if state.showsStudioBrowser {
                StudioBrowser(state: state)
                Divider()
            }
            VStack(spacing: 0) {
                MetalViewport(state: state)
                    // Single bottom HUD row prevents the status pill and Mix/Pin pills from ever
                    // colliding on compact windows (e.g. 900×650).
                    .overlay(alignment: .bottom) {
                        HStack(alignment: .bottom, spacing: 8) {
                            DebugViewKey(view: state.debugView, progress: state.renderProgress,
                                         compact: state.isCompactWindow)
                            Spacer(minLength: 4)
                            MixLabel(state: state, compact: state.isCompactWindow)
                            PinSnapshotPill(state: state)
                                .fixedSize()
                        }
                        .padding(10)
                    }
                    // Render strips stack above the Move pill so they never collide during renders.
                    .overlay(alignment: .top) {
                        VStack(spacing: 8) {
                            FinalRenderStrip(state: state)
                            VideoRenderStrip(state: state)
                            MoveTargetPill(state: state)
                                .padding(.top, hasTopRenderStrip ? 0 : 10)
                        }
                    }
                // Pinned visual snapshots sit above the bottom bars once any are pinned.
                if !state.snapshots.isEmpty {
                    Divider()
                    SnapshotStrip(state: state)
                }
                // Decoupled bottom bars: Explore shows Mixer, Edit hides both, Animate shows Timeline.
                if state.showsMixer {
                    Divider()
                    MixerStrip(state: state)
                }
                if state.showsTimeline {
                    Divider()
                    TimelineRow(state: state)
                        .background(.bar)
                }
            }
        }
        .frame(minWidth: 400, minHeight: 300)
        // The standard Mac side panel: it takes its width from the viewport rather than
        // covering it, and hiding it gives the viewport the whole window again.
        .inspector(isPresented: $state.showsInspector) {
            Inspector(state: state)
                .inspectorColumnWidth(min: 280, ideal: 310, max: 420)
        }
        .toolbar { toolbar }
        // The open file's name ("Untitled" until saved), its icon and the unsaved-changes dot,
        // like any Mac document window.
        .navigationTitle(state.displayName)
        .background(DocumentWindowState(state: state))
        .preferredColorScheme(state.windowAppearance.colorScheme)
        // Presets may have been added or deleted in Finder (Show Presets Folder).
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.reloadPresets()
        }
        .sheet(isPresented: $state.showsFinalRenderDialog) {
            FinalRenderDialog(state: state)
                .preferredColorScheme(state.windowAppearance.colorScheme)
        }
        .sheet(isPresented: $state.showsVideoRenderDialog) {
            VideoRenderDialog(state: state)
                .preferredColorScheme(state.windowAppearance.colorScheme)
        }
        .sheet(isPresented: $state.showsVariations) {
            VariationsSheet(state: state)
                .preferredColorScheme(state.windowAppearance.colorScheme)
        }
        // While a final render or video runs the close button is greyed out (⌘W too); quitting asks
        // instead (AppDelegate). Otherwise a close goes through Quit (`CloseGuard`).
        .windowDismissBehavior(state.isRendering ? .disabled : .automatic)
        .onChange(of: undoManager, initial: true) { state.undoManager = undoManager }
    }

    // MARK: Toolbar

    /// Decluttered Darkroom toolbar: Studio toggle, Explore/Edit/Animate switcher, collapsed
    /// Viewport Quality popover, Render button, Shortcuts popover, and Inspector toggle.
    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Toggle(isOn: $state.showsStudioBrowser) {
                Label("Studio", systemImage: "sidebar.leading")
            }
            .help("Show or hide the visual Preset & Symmetry browser (⌥⌘B)")
        }

        ToolbarItem(placement: .principal) {
            Picker("Workspace Mode", selection: Binding(
                get: { state.workspaceMode },
                set: { state.applyWorkspaceMode($0) }
            )) {
                ForEach(WorkspaceMode.allCases, id: \.self) { mode in
                    Text(mode.name).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(minWidth: 210)
            .help("Switch workspace layout: Explore (Studio + Mixer), Edit (Inspector), or Animate (Inspector + Timeline). Shortcuts: ⌃⌘1–⌃⌘3.")
        }

        ToolbarItem(placement: .primaryAction) {
            let qualityLabel = ViewportQualityPopover.summary(
                view: state.debugView,
                samples: state.sampleTarget,
                denoise: state.denoise
            )
            Button {
                state.showsViewportQuality.toggle()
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
            .popover(isPresented: $state.showsViewportQuality, arrowEdge: .bottom) {
                ViewportQualityPopover(state: state)
            }
            .help("Viewport Quality: debug view, sample target, MetalFX Denoise, and HDR Highlights.")
            .accessibilityLabel("Viewport Quality")
            .accessibilityValue(qualityLabel)
        }

        ToolbarSpacer(.fixed, placement: .primaryAction)

        ToolbarItemGroup(placement: .primaryAction) {
            Button { state.showsFinalRenderDialog = true } label: {
                Label("Render…", systemImage: "camera.aperture")
            }
            .disabled(state.isRendering)
            .help("Render Final Image… (⌘R)")

            Button { state.showsShortcuts.toggle() } label: {
                Label("Shortcuts & Gestures", systemImage: "questionmark.circle")
            }
            .popover(isPresented: $state.showsShortcuts, arrowEdge: .bottom) {
                ShortcutsPopover()
                    .preferredColorScheme(state.windowAppearance.colorScheme)
            }
            .help("Show keyboard shortcuts and viewport gestures (⌘/)")

            Toggle(isOn: $state.showsInspector) {
                Label("Inspector", systemImage: "sidebar.trailing")
            }
            .help("Show or hide the inspector (⌃⌘I)")
        }
    }

    /// Every possible width extreme for the Viewport Quality pill (all debug view names plus the
    /// widest shaded summary), so `NSToolbar` allocates steady width from launch.
    private static let qualityPillTemplates: [String] =
        DebugView.allCases.map(\.name) + ["\(AppState.sampleTargetChoices.max() ?? 16384) · Denoise"]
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
            appearance: state.windowAppearance,
            onWidthChange: { width in
                state.setCompactWindow(width < WorkspaceMode.compactSidePanelThreshold)
            },
            onWindow: { window in
                if state.mainWindow !== window { state.mainWindow = window }
            }
        )
    }
}
