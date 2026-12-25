import AppKit
import SwiftUI

/// File → Render Final Image… (⌘R): size, samples and format, with an estimate of time and
/// memory. Render asks where to save, then the render runs while the window stays usable
/// (`AppState+FinalRender`, progress in `FinalRenderStrip`).
struct FinalRenderDialog: View {
    @Bindable var state: AppState
    @Environment(\.dismiss) private var dismiss
    /// The trial render's seconds per pixel per sample (`ExportTrial`): nil until the first
    /// trial is done, then kept while a newer one runs, so the line doesn't flicker.
    @State private var secondsPerPixelSample: Double?
    /// True if the last trial gave no number: the estimate then leaves the time out.
    @State private var trialFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Render Final Image").font(.headline)
            Form {
                Picker("Size", selection: $state.finalRenderSettings.size) {
                    ForEach(FinalRenderSettings.sizeChoices, id: \.self) { size in
                        Text(size.name(window: state.viewport.renderProgress.pixelSize)).tag(size)
                    }
                }
                if state.finalRenderSettings.size == .custom {
                    LabeledContent("Width × height") {
                        HStack(spacing: 4) {
                            NumberField(label: "Width", value: side(\.customWidth),
                                        format: .number.precision(.fractionLength(0)))
                            Text("×")
                            NumberField(label: "Height", value: side(\.customHeight),
                                        format: .number.precision(.fractionLength(0)))
                        }
                        .frame(width: 160)
                    }
                }
                Picker("Samples", selection: $state.finalRenderSettings.samples) {
                    ForEach(FinalRenderSettings.sampleChoices, id: \.self) { Text("\($0)").tag($0) }
                }
                Toggle("Adaptive sampling", isOn: $state.finalRenderSettings.adaptiveSampling)
                    .help("Stop shooting samples on clean backdrop and flat areas while keeping full samples on noisy crevices, metals, and out-of-focus edges.")
                if state.finalRenderSettings.isDraft {
                    Text("Draft: a little grainy. The window looks cleaner below 128 samples because it's denoised; the file isn't.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Picker("Format", selection: $state.finalRenderSettings.format) {
                    ForEach(FinalRenderSettings.Format.allCases, id: \.self) { format in
                        Text(format.name).tag(format)
                    }
                }
                .pickerStyle(.radioGroup)
                Text(formatNote).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(estimate).font(.callout).monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Render…") {
                    FileMenu.afterEditing {
                        dismiss()
                        chooseFileAndRender()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        // Again when the shape changes (the sides show more or less); size and samples only scale it.
        .task(id: aspect) {
            let cost = await state.measureExportCost?([(state.shownScene, 0)], aspect)
            guard !Task.isCancelled else { return }  // a newer trial took over
            secondsPerPixelSample = cost
            trialFailed = cost == nil
        }
        .onAppear { publishDialog() }
        .onChange(of: dialogSummary) { publishDialog() }
        .onDisappear { state.openDialog = nil }
    }

    private var dialogSummary: [String] {
        var lines: [String] = []
        if state.finalRenderSettings.isDraft {
            lines.append("Draft: a little grainy. The window looks cleaner below 128 samples because it's denoised; the file isn't.")
        }
        lines.append(formatNote)
        lines.append(estimate)
        return lines
    }

    private func publishDialog() {
        guard state.controlRegister != nil, state.showsFinalRenderDialog else { return }
        state.openDialog = ControlAlert.Dialog(
            title: "Render Final Image",
            lines: dialogSummary,
            buttons: [
                .init(title: "Cancel", isCancel: true) {
                    state.openDialog = nil
                    dismiss()
                },
                .init(title: "Render…", isDefault: true) {
                    FileMenu.afterEditing {
                        state.openDialog = nil
                        dismiss()
                        chooseFileAndRender()
                    }
                },
            ]
        )
    }

    private var aspect: Double {
        let size = state.finalRenderPixelSize
        return Double(size.x) / Double(max(size.y, 1))
    }

    private func side(_ keyPath: WritableKeyPath<FinalRenderSettings, Int>) -> Binding<Double> {
        Binding(get: { Double(state.finalRenderSettings[keyPath: keyPath]) },
                set: { state.finalRenderSettings[keyPath: keyPath] = Int($0.rounded()).clamped(to: FinalRenderSettings.sideRange) })
    }

    private var formatNote: String {
        switch state.finalRenderSettings.format {
        case .png: "The window's picture (HDR highlights off), with the scene inside: File → Open brings it back."
        case .png16: "The same, with 16 bits per color: smooth gradients when edited heavily elsewhere."
        case .hdr: "HDR highlights kept: Preview and Photos show them on an HDR screen, and the ordinary picture elsewhere. Scene inside."
        case .exr: "The light before the tone curve, nothing clipped, for finishing in another app. The scene is saved beside it as a .exr.json file."
        }
    }

    /// "5760 × 3600 · about 4 min · 0.5 GB of memory" (a PNG; 1.0 GB as HEIC), plus a note if the
    /// shape differs from the window's. "measuring time…" until the trial is done.
    private var estimate: String {
        let settings = state.finalRenderSettings
        let size = state.finalRenderPixelSize
        let window = state.viewport.renderProgress.pixelSize
        var parts = ["\(size.x) × \(size.y)"]
        if let secondsPerPixelSample {
            let prefix = settings.usesAdaptiveSampling ? "up to about " : "about "
            parts.append(prefix + RenderText.duration(ExportEstimate.seconds(
                secondsPerPixelSample: secondsPerPixelSample, pixels: size, samples: settings.samples,
                sixteenBit: settings.format != .png)))
        } else if !trialFailed {
            parts.append("measuring time…")
        }
        // The GPU's sum (plus 4 B/px adaptive variance when active) and finished picture, plus
        // the picture's copy in CPU memory while saving.
        let adaptiveBytes = settings.usesAdaptiveSampling ? 4 : 0
        let bytes = Int64(size.x) * Int64(size.y) * Int64(16 + adaptiveBytes + 2 * settings.format.bytesPerPixel)
        parts.append(RenderText.gigabytes(bytes) + " of memory")
        var text = parts.joined(separator: " · ")
        let aspect = Double(size.x) / Double(size.y), windowAspect = Double(window.x) / Double(max(window.y, 1))
        if abs(aspect / windowAspect - 1) > 0.01 {
            text += "\nA different shape from the window: the height shows the same, the sides show "
                + (aspect > windowAspect ? "more." : "less.")
        }
        return text
    }

    private func chooseFileAndRender() {
        // Before the save box: Cancel leaves the kept render in the strip and starts nothing.
        guard state.confirmLosingUnsavedFinalRender(by: .newRender) else { return }
        let format = state.finalRenderSettings.format
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format.contentType]
        panel.nameFieldStringValue = state.finalRenderName + "." + (format.contentType.preferredFilenameExtension ?? "png")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        state.startFinalRender(to: url, discardingUnsaved: true)
    }
}
