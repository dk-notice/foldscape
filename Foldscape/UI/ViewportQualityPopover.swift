import AppKit
import SwiftUI

/// Collapses the six viewing-only viewport controls (Debug View, Samples, Preview resolution,
/// Target fps, MetalFX Denoise, and HDR Highlights) into one toolbar popover so the main toolbar
/// stays uncluttered. None of these settings are saved in scene files or recorded in undo history.
struct ViewportQualityPopover: View {
    @Bindable var state: AppState

    /// Compact summary label for the toolbar pill, e.g. "32 · Denoise", "128 · Raw", or the
    /// active debug view's name (debug views always render 1 sample).
    static func summary(view: DebugView, samples: Int, denoise: Bool, compact: Bool = false) -> String {
        if view != .shaded {
            return view.name
        }
        if compact { return "\(samples)" }
        return denoise ? "\(samples) · Denoise" : "\(samples) · Raw"
    }

    private var screenCanShowHDR: Bool {
        NSScreen.screens.contains { $0.maximumPotentialExtendedDynamicRangeColorComponentValue > 1 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // The note is a line of its own: beside the heading it wrapped at this width.
            VStack(alignment: .leading, spacing: 2) {
                Text("Viewport Quality")
                    .font(.headline)
                Text("Not saved with the scene")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                menuRow("View", selection: Bindable(state.viewport).debugView, DebugView.allCases, name: \.name)
                .help("What the picture shows: the shaded render or a debug view (⌘1–⌘8).")

                menuRow("Samples", selection: Bindable(state.viewport).sampleTarget, ViewportState.sampleTargetChoices) { "\($0.formatted()) samples" }
                .help("How many samples per pixel the viewport refines to before resting. Remembered across launches.")

                Divider()

                menuRow("Preview", selection: Bindable(state.viewport).previewResolution, PreviewResolution.allCases, name: \.name)
                .help("Moving-preview resolution while orbiting or dragging. Auto adapts between 50% and 33%; Full keeps 100% native resolution; 720p–180p lock a lighter preview height for heavy scenes.")

                menuRow("Target fps", selection: Bindable(state.viewport).previewFrameRateFloor, PreviewFrameRateFloor.allCases,
                        name: \.name)
                .disabled(state.viewport.previewResolution != .auto)
                .help(state.viewport.previewResolution == .auto
                      ? "Adaptive preview frame-rate floor in Auto mode. Lower keeps a sharper preview longer; 120 fps shrinks earlier for ProMotion smoothness."
                      : "Target fps applies when Preview is set to Auto.")

                Divider()

                Toggle("MetalFX Denoise", isOn: Bindable(state.viewport).denoise)
                    .help("Denoise the picture while it refines (⌘D). Final renders are never denoised.")

                Toggle("HDR Highlights", isOn: Bindable(state.viewport).hdr)
                    .disabled(!screenCanShowHDR)
                    .help("On a display that can show light brighter than white, let the brightest highlights use it.")
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 264)
        .preferredColorScheme(state.workspace.windowAppearance.colorScheme)
    }

    /// One labelled pop-up menu of the popover, all the same width and ending at the popover's
    /// right edge.
    private func menuRow<Value: Hashable>(_ title: String, selection: Binding<Value>, _ values: [Value],
                                          name: @escaping (Value) -> String) -> some View {
        // An HStack with a Spacer, not LabeledContent: outside a Form that puts the menu
        // straight after its label, so each started where its label ended.
        HStack(spacing: 8) {
            Text(title)
            Spacer(minLength: 0)
            Picker(title, selection: selection) {
                ForEach(values, id: \.self) { Text(name($0)).tag($0) }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            // Without this the pop-up button is only as wide as its own title.
            .buttonSizing(.flexible)
            .frame(width: 146)
        }
    }
}
