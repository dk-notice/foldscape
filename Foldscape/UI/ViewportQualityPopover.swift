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
            HStack(alignment: .firstTextBaseline) {
                Text("Viewport Quality")
                    .font(.headline)
                Spacer()
                Text("Not saved")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                LabeledContent("View") {
                    Picker("View", selection: $state.debugView) {
                        ForEach(DebugView.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 146, alignment: .trailing)
                }
                .help("What the picture shows: the shaded render or a debug view (⌘1–⌘7).")

                LabeledContent("Samples") {
                    Picker("Samples", selection: $state.sampleTarget) {
                        ForEach(AppState.sampleTargetChoices, id: \.self) {
                            Text("\($0) samples").tag($0)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 146, alignment: .trailing)
                }
                .help("How many samples per pixel the viewport refines to before resting. Remembered across launches.")

                Divider()

                LabeledContent("Preview") {
                    Picker("Preview", selection: $state.previewResolution) {
                        ForEach(PreviewResolution.allCases, id: \.self) {
                            Text($0.name).tag($0)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 146, alignment: .trailing)
                }
                .help("Moving-preview resolution while orbiting or dragging. Auto adapts between 50% and 33%; Full keeps 100% native resolution; 720p–180p lock a lighter preview height for heavy scenes.")

                LabeledContent("Target fps") {
                    Picker("Target fps", selection: $state.previewFrameRateFloor) {
                        ForEach(PreviewFrameRateFloor.allCases, id: \.self) {
                            Text($0.name).tag($0)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 146, alignment: .trailing)
                }
                .disabled(state.previewResolution != .auto)
                .help(state.previewResolution == .auto
                      ? "Adaptive preview frame-rate floor in Auto mode. Lower keeps a sharper preview longer; 120 fps shrinks earlier for ProMotion smoothness."
                      : "Target fps applies when Preview is set to Auto.")

                Divider()

                Toggle("MetalFX Denoise", isOn: $state.denoise)
                    .help("Denoise the picture while it refines (⌘D). Final renders are never denoised.")

                Toggle("HDR Highlights", isOn: $state.hdr)
                    .disabled(!screenCanShowHDR)
                    .help("On a display that can show light brighter than white, let the brightest highlights use it.")
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 264)
        .preferredColorScheme(state.windowAppearance.colorScheme)
    }
}
