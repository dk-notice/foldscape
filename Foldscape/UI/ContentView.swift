import AppKit
import SwiftUI

/// Everything inside the main window: the viewport with the debug view's key over it, the strip
/// under it (mixer and timeline), the inspector on the right, and the
/// viewing choices in the toolbar.
struct ContentView: View {
    @Bindable var state: AppState
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        HStack(spacing: 0) {
            if state.showsStudioBrowser {
                StudioBrowser(state: state)
                Divider()
            }
            VStack(spacing: 0) {
                MetalViewport(state: state)
                    .overlay(alignment: .bottomLeading) { DebugViewKey(view: state.debugView, progress: state.renderProgress) }
                    .overlay(alignment: .bottomTrailing) { MixLabel(state: state) }
                    // At the top: the debug key fills the bottom-left corner, and a narrow window has no room for both.
                    .overlay(alignment: .top) {
                        VStack(spacing: 0) {
                            FinalRenderStrip(state: state)
                            VideoRenderStrip(state: state)
                        }
                    }
                // Pinned visual snapshots sit just above the mixer/timeline once any are pinned.
                if !state.snapshots.isEmpty {
                    Divider()
                    SnapshotStrip(state: state)
                }
                // Its own space under the picture rather than over it: nothing hides part of the image.
                if state.showsMixer {
                    Divider()
                    MixerStrip(state: state)
                }
            }
        }
        .frame(minWidth: 400, minHeight: 300)
        // The standard Mac side panel: it takes its width from the viewport rather than
        // covering it, and hiding it gives the viewport the whole window again.
        .inspector(isPresented: $state.showsInspector) {
            Inspector(state: state)
                .inspectorColumnWidth(min: 280, ideal: 320, max: 420)
        }
        .toolbar { toolbar }
        // The open file's name ("Untitled" until saved), its icon and the unsaved-changes dot,
        // like any Mac document window.
        .navigationTitle(state.displayName)
        .background(DocumentWindowState(state: state))
        // Presets may have been added or deleted in Finder (Show Presets Folder).
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.reloadPresets()
        }
        .sheet(isPresented: $state.showsFinalRenderDialog) {
            FinalRenderDialog(state: state)
        }
        .sheet(isPresented: $state.showsVideoRenderDialog) {
            VideoRenderDialog(state: state)
        }
        .sheet(isPresented: $state.showsVariations) {
            VariationsSheet(state: state)
        }
        // While a final render or video runs the close button is greyed out (⌘W too); quitting asks
        // instead (AppDelegate). Otherwise a close goes through Quit (`CloseGuard`).
        .windowDismissBehavior(state.isRendering ? .disabled : .automatic)
        .onChange(of: undoManager, initial: true) { state.undoManager = undoManager }
    }

    // MARK: Toolbar

    /// Viewing choices for the picture (not part of the scene: not saved, not undone), then the
    /// final render, the mixer strip and the inspector.
    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Toggle(isOn: $state.showsStudioBrowser) {
                Label("Presets & Symmetries", systemImage: "square.grid.2x2")
            }
            .help("Show or hide the visual Preset & Symmetry browser (⌥⌘B)")
            Button { FileMenu.afterEditing { state.openVariations() } } label: {
                Label("Variations", systemImage: "square.grid.3x3")
            }
            .help("Open the 3×3 Variations grid to explore gentle mutations visually (⌥⌘V)")
            Button { FileMenu.afterEditing { state.pinSnapshot() } } label: {
                Label("Pin Snapshot", systemImage: "pin")
            }
            .help("Pin the current picture as a visual snapshot bookmark (⌘B)")
        }
        ToolbarSpacer(.fixed)
        ToolbarItem {
            Picker("Move", selection: $state.moveTarget) {
                ForEach(MoveTarget.allCases, id: \.self) { target in
                    Label(target.name, systemImage: target.systemImage)
                        .accessibilityLabel(target.name)  // not the symbol's own name
                        .tag(target)
                }
            }
            .pickerStyle(.segmented)
            .help("What a drag in the picture moves: the camera, the light picked in the Light tab, or the fractal (Shift-drag slides it). Option-drag always moves that light.")
        }
        ToolbarSpacer(.fixed)
        ToolbarItemGroup {
            // Menus holding an inline picker rather than pop-up pickers: a pop-up opens with the
            // current choice over the button, so at the top of the screen it is cut off and
            // scrolls; a menu drops down, with the current choice ticked (step 34a).
            Menu {
                Picker("View", selection: $state.debugView) {
                    ForEach(DebugView.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                widestOf(DebugView.allCases.map(\.name), showing: state.debugView.name)
            }
            .accessibilityLabel("View")
            .accessibilityValue(state.debugView.name)
            .help("What the picture shows: the shaded render or a debug view (⌘1–⌘7)")
            Menu {
                Picker("Samples", selection: $state.sampleTarget) {
                    ForEach(AppState.sampleTargetChoices, id: \.self) { Text("\($0) samples").tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                widestOf(AppState.sampleTargetChoices.map { "\($0) samples" }, showing: "\(state.sampleTarget) samples")
            }
            .accessibilityLabel("Samples")
            .accessibilityValue("\(state.sampleTarget) samples")
            .help("How many samples per pixel the picture refines to")
        }
        ToolbarSpacer(.fixed)
        ToolbarItemGroup {
            Toggle(isOn: $state.denoise) {
                Label("Denoise", systemImage: "wand.and.sparkles")
            }
            .help("Denoise the picture while it refines (⌘D)")
            // Greyed out where no screen can go past white (macOS reports a potential of 1).
            Toggle(isOn: $state.hdr) {
                Label("HDR Highlights", systemImage: "sun.max")
            }
            .disabled(!screenCanShowHDR)
            .help("HDR highlights: on a screen that can show light brighter than white, let the brightest highlights use it.")
        }
        ToolbarSpacer(.fixed)
        ToolbarItemGroup {
            Button { state.showsFinalRenderDialog = true } label: {
                Label("Render Final Image", systemImage: "camera.aperture")
            }
            .disabled(state.isRendering)
            .help("Render Final Image… (⌘R)")
            Toggle(isOn: $state.showsMixer) {
                Label("Mixer and Timeline", systemImage: "rectangle.bottomthird.inset.filled")
            }
            .help("Show or hide the mixer and timeline under the picture (⌥⌘M)")
        }
        ToolbarItemGroup {
            Button { state.showsShortcuts.toggle() } label: {
                Label("Shortcuts & Gestures", systemImage: "questionmark.circle")
            }
            .popover(isPresented: $state.showsShortcuts, arrowEdge: .bottom) {
                ShortcutsPopover()
            }
            .help("Show keyboard shortcuts and viewport gestures (⌘/)")
            Button { state.showsInspector.toggle() } label: {
                Label("Inspector", systemImage: "sidebar.trailing")
            }
            .help("Show or hide the inspector (⌃⌘I)")
        }
    }

    /// A menu's label as wide as its widest choice, so the toolbar doesn't shift when the
    /// choice changes (a pop-up sized itself that way; a menu sizes to its label).
    private func widestOf(_ choices: [String], showing shown: String) -> some View {
        ZStack {
            ForEach(choices, id: \.self) { Text($0).hidden() }
            Text(shown)
        }
    }

    private var screenCanShowHDR: Bool {
        NSScreen.screens.contains { $0.maximumPotentialExtendedDynamicRangeColorComponentValue > 1 }
    }
}

/// The window's unsaved dot and file icon, read in this small view's own body: working out
/// `hasUnsavedChanges` compares whole scenes and timelines, and read in `ContentView` every
/// scene edit would rebuild the whole window's view.
private struct DocumentWindowState: View {
    let state: AppState

    var body: some View {
        DocumentWindow(isEdited: state.hasUnsavedChanges, url: state.fileURL) { window in
            if state.mainWindow !== window { state.mainWindow = window }
        }
    }
}
