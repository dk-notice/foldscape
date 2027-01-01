import AppKit
import SwiftUI

/// Collapses the viewing-only viewport controls (Debug View, Samples, the aspect lock, the composition guides, Preview
/// resolution, Target fps, MetalFX Denoise, and HDR Highlights) into one toolbar popover so the main toolbar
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

    private var aspectLock: AspectLock { state.viewport.aspectLock }

    /// The shape goes through `choose`, which stands the frame upright for the iPhone.
    private var aspectShape: Binding<AspectLock.Shape> {
        Binding(get: { state.viewport.aspectLock.shape }, set: { state.viewport.aspectLock.choose($0) })
    }

    /// One number box of the Custom shape; the number is taken on Return or when the box is left.
    private func customSide(_ title: String, value: Double, set: @escaping (Double) -> Void) -> some View {
        TextField(title, value: Binding(get: { value }, set: set), format: .number.precision(.fractionLength(0...3)))
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .frame(width: 58)
            .accessibilityLabel("Custom \(title)")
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

                menuRow("Aspect", selection: aspectShape, AspectLock.Shape.allCases) { aspectLock.name(of: $0) }
                .help("The shape the picture is held to, with a dark matte around it, so opening a panel never changes what is in the frame. Free fills the window; 2.39:1 is also an ultrawide monitor's shape. Remembered across launches.")

                if aspectLock.shape == .custom {
                    HStack(spacing: 6) {
                        Text("Custom")
                        Spacer(minLength: 0)
                        customSide("Width", value: aspectLock.customWidth) {
                            state.viewport.aspectLock.setCustom(width: $0, height: aspectLock.customHeight)
                        }
                        Text(":")
                        customSide("Height", value: aspectLock.customHeight) {
                            state.viewport.aspectLock.setCustom(width: aspectLock.customWidth, height: $0)
                        }
                    }
                    .help("Width and height of the Custom shape, as a ratio or a pixel size: 4 : 5 is an upright frame, and so is 1080 : 1350. The frame is never longer than 4 : 1.")
                }

                Toggle("Portrait", isOn: Bindable(state.viewport).aspectLock.isPortrait)
                    .disabled(!aspectLock.canFlip)
                    .help("Stand the frame upright: 16:9 becomes 9:16. The choice is kept when the shape changes.")

                guidesRow
                .help("Composition guides drawn over the picture: thirds, the golden ratio, diagonals, a center cross, and what an iPhone's Lock Screen or the Reels app covers in their own frames. Never in a saved image or video. Remembered across launches.")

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

    /// The composition guides (step 76): a menu of checkmarks, since several can be on at once.
    /// Its title says what is drawn now.
    private var guidesRow: some View {
        let guides = state.viewport.compositionGuides
        let ratio = aspectLock.ratio
        let drawn = guides.drawn(ratio: ratio)
        let title = switch drawn.count {
        case 0: "None"
        case 1: drawn[0].name
        default: "\(drawn.count) guides"
        }
        return HStack(spacing: 8) {
            Text("Guides")
            Spacer(minLength: 0)
            Menu(title) {
                Toggle("Show Guides", isOn: Binding(
                    get: { guides.isShown && !guides.chosen.isEmpty },
                    set: { state.viewport.compositionGuides.show($0) }
                ))
                Divider()
                ForEach(CompositionGuides.Guide.allCases, id: \.self) { guide in
                    Toggle(guide.name, isOn: Binding(
                        get: { guides.chosen.contains(guide) },
                        set: { state.viewport.compositionGuides.set(guide, on: $0) }
                    ))
                    .disabled(!CompositionGuides.isOffered(guide, ratio: ratio))
                }
            }
            .buttonSizing(.flexible)
            .frame(width: 146)
            .accessibilityLabel("Guides")
        }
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
