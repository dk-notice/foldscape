import SwiftUI

/// Everything inside the main window: the viewport with the debug view's key over it,
/// and the inspector beside it on the right.
struct ContentView: View {
    let state: AppState
    /// Open at launch; the toolbar button and View → Show/Hide Inspector toggle it. A view
    /// choice, so it lives here rather than in the scene.
    @State private var showsInspector = true
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        MetalViewport(state: state)
            .overlay(alignment: .bottomLeading) { DebugViewKey(view: state.debugView, progress: state.renderProgress) }
            // At the top: the debug key fills the bottom-left corner, and a narrow window has no room for both.
            .overlay(alignment: .top) { FinalRenderStrip(state: state) }
            .frame(minWidth: 400, minHeight: 300)
            // The standard Mac side panel: it takes its width from the viewport rather than
            // covering it, and hiding it gives the viewport the whole window again.
            .inspector(isPresented: $showsInspector) {
                Inspector(state: state)
                    .inspectorColumnWidth(min: 260, ideal: 290, max: 400)
            }
            .toolbar {
                Button { showsInspector.toggle() } label: {
                    Label("Inspector", systemImage: "sidebar.trailing")
                }
                .help("Show or hide the inspector")
            }
            // The open file's name, like any Mac document window.
            .navigationTitle(state.fileURL?.deletingPathExtension().lastPathComponent ?? "Foldscape")
            // Presets may have been added or deleted in Finder (Show Presets Folder).
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                state.reloadPresets()
            }
            .sheet(isPresented: Binding(get: { state.showsFinalRenderDialog },
                                        set: { state.showsFinalRenderDialog = $0 })) {
                FinalRenderDialog(state: state)
            }
            .onAppear { state.undoManager = undoManager }
            // Closing the only window quits, so while a final render runs the close button is
            // greyed out (⌘W too); quitting asks instead (AppDelegate). SwiftUI's own switch:
            // a "really close?" prompt would mean taking the window's delegate from SwiftUI.
            .windowDismissBehavior(state.finalRender == nil ? .automatic : .disabled)
            .onChange(of: undoManager) { state.undoManager = undoManager }
    }
}
