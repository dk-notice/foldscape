import AppKit
import SwiftUI

/// Everything inside the main window: the viewport with the debug view's key over it, the strip
/// under it (mixer and timeline), the inspector on the right, and the
/// viewing choices in the toolbar.
struct ContentView: View {
    let state: AppState
    @Environment(\.undoManager) private var undoManager

    var body: some View {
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
            // Its own space under the picture rather than over it: nothing hides part of the image.
            if state.showsMixer {
                Divider()
                MixerStrip(state: state)
            }
        }
        .frame(minWidth: 400, minHeight: 300)
        // The standard Mac side panel: it takes its width from the viewport rather than
        // covering it, and hiding it gives the viewport the whole window again.
        .inspector(isPresented: Binding(get: { state.showsInspector }, set: { state.showsInspector = $0 })) {
            Inspector(state: state)
                // It shows the scene at the cursor, not the playing picture: no edits until paused.
                .disabled(state.isPlaying)
                .inspectorColumnWidth(min: 280, ideal: 320, max: 420)
        }
        .toolbar { toolbar }
        // The open file's name ("Untitled" until saved), its icon and the unsaved-changes dot,
        // like any Mac document window.
        .navigationTitle(state.displayName)
        .background(DocumentWindow(isEdited: state.hasUnsavedChanges, url: state.fileURL))
        // Presets may have been added or deleted in Finder (Show Presets Folder).
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.reloadPresets()
        }
        .sheet(isPresented: Binding(get: { state.showsFinalRenderDialog },
                                    set: { state.showsFinalRenderDialog = $0 })) {
            FinalRenderDialog(state: state)
        }
        .sheet(isPresented: Binding(get: { state.showsVideoRenderDialog },
                                    set: { state.showsVideoRenderDialog = $0 })) {
            VideoRenderDialog(state: state)
        }
        .onAppear { state.undoManager = undoManager }
        // While a final render or video runs the close button is greyed out (⌘W too); quitting asks
        // instead (AppDelegate). Otherwise a close goes through Quit (`CloseGuard`).
        .windowDismissBehavior(state.isRendering ? .disabled : .automatic)
        .onChange(of: undoManager) { state.undoManager = undoManager }
    }

    // MARK: Toolbar

    /// Viewing choices for the picture (not part of the scene: not saved, not undone), then the
    /// final render, the mixer strip and the inspector.
    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Picker("View", selection: Binding(get: { state.debugView }, set: { state.debugView = $0 })) {
                ForEach(DebugView.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            .help("What the picture shows: the shaded render or a debug view (⌘1–⌘7)")
            Picker("Samples", selection: Binding(get: { state.sampleTarget }, set: { state.sampleTarget = $0 })) {
                ForEach(AppState.sampleTargetChoices, id: \.self) { Text("\($0) samples").tag($0) }
            }
            .help("How many samples per pixel the picture refines to")
        }
        ToolbarSpacer(.fixed)
        ToolbarItemGroup {
            Toggle(isOn: Binding(get: { state.denoise }, set: { state.denoise = $0 })) {
                Label("Denoise", systemImage: "wand.and.sparkles")
            }
            .help("Denoise the picture while it refines (⌘D)")
            // Greyed out where no screen can go past white (macOS reports a potential of 1).
            Toggle(isOn: Binding(get: { state.hdr }, set: { state.hdr = $0 })) {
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
            Toggle(isOn: Binding(get: { state.showsMixer }, set: { state.showsMixer = $0 })) {
                Label("Mixer and Timeline", systemImage: "rectangle.bottomthird.inset.filled")
            }
            .help("Show or hide the mixer and timeline under the picture (⌥⌘M)")
        }
        ToolbarItem {
            Button { state.showsInspector.toggle() } label: {
                Label("Inspector", systemImage: "sidebar.trailing")
            }
            .help("Show or hide the inspector (⌃⌘I)")
        }
    }

    private var screenCanShowHDR: Bool {
        NSScreen.screens.contains { $0.maximumPotentialExtendedDynamicRangeColorComponentValue > 1 }
    }
}
