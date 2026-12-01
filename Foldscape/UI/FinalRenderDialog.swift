import AppKit
import SwiftUI

/// File → Render Final Image… (⌘R): size, samples and format, with an estimate of time and
/// memory. Render asks where to save, then the render runs while the window stays usable
/// (`AppState+FinalRender`, progress in `FinalRenderStrip`).
struct FinalRenderDialog: View {
    let state: AppState
    @Environment(\.dismiss) private var dismiss

    private var settings: Binding<FinalRenderSettings> {
        Binding(get: { state.finalRenderSettings }, set: { state.finalRenderSettings = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Render Final Image").font(.headline)
            Form {
                Picker("Size", selection: settings.size) {
                    ForEach(FinalRenderSettings.sizeChoices, id: \.self) { size in
                        Text(name(of: size)).tag(size)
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
                Picker("Samples", selection: settings.samples) {
                    ForEach(FinalRenderSettings.sampleChoices, id: \.self) { Text("\($0)").tag($0) }
                }
                if state.finalRenderSettings.isDraft {
                    Text("Draft: a little grainy. The window looks cleaner below 128 samples because it's denoised; the file isn't.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Picker("Format", selection: settings.format) {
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
                    dismiss()
                    FileMenu.afterEditing { chooseFileAndRender() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private func side(_ keyPath: WritableKeyPath<FinalRenderSettings, Int>) -> Binding<Double> {
        Binding(get: { Double(state.finalRenderSettings[keyPath: keyPath]) },
                set: { state.finalRenderSettings[keyPath: keyPath] = Int($0.rounded()).clamped(to: FinalRenderSettings.sideRange) })
    }

    private func name(of size: FinalRenderSettings.Size) -> String {
        Self.name(of: size, window: state.renderProgress.pixelSize)
    }

    /// "Window × 2 (2880 × 1800)", "HD (1920 × 1080)", "Custom" (also the video dialog's sizes).
    static func name(of size: FinalRenderSettings.Size, window: SIMD2<Int>) -> String {
        switch size {
        case .window(let scale):
            let label = scale == 1 ? "Window size" : "Window × \(scale)"
            return "\(label) (\(window.x * scale) × \(window.y * scale))"
        case .fixed(let width, let height, let name): return "\(name) (\(width) × \(height))"
        case .custom: return "Custom"
        }
    }

    private var formatNote: String {
        switch state.finalRenderSettings.format {
        case .png: "The window's picture (HDR highlights off), with the scene inside: File → Open brings it back."
        case .png16: "The same, with 16 bits per color: smooth gradients when edited heavily elsewhere."
        case .hdr: "HDR highlights kept: Preview and Photos show them on an HDR screen, and the ordinary picture elsewhere. Scene inside."
        case .exr: "The light before the tone curve, nothing clipped, for finishing in another app. The scene is saved beside it as a .exr.json file."
        }
    }

    /// "5760 × 3600 · about 4 min · 1.7 GB of memory", plus a note if the shape differs from the window's.
    private var estimate: String {
        let settings = state.finalRenderSettings
        let size = state.finalRenderPixelSize
        let pixels = Double(size.x * size.y)
        let window = state.renderProgress.pixelSize
        var parts = ["\(size.x) × \(size.y)"]
        if let seconds = state.estimatedRenderSeconds(pixels: size, samples: settings.samples) {
            parts.append("about " + Self.duration(seconds))
        }
        // The GPU's sum and finished picture, plus the picture's copy in CPU memory while saving.
        let bytes = pixels * Double(16 + 2 * settings.format.bytesPerPixel)
        parts.append("\((bytes / 1e9).formatted(.number.precision(.fractionLength(1)))) GB of memory")
        var text = parts.joined(separator: " · ")
        let aspect = Double(size.x) / Double(size.y), windowAspect = Double(window.x) / Double(max(window.y, 1))
        if abs(aspect / windowAspect - 1) > 0.01 {
            text += "\nA different shape from the window: the height shows the same, the sides show "
                + (aspect > windowAspect ? "more." : "less.")
        }
        return text
    }

    /// "40 s", "4 min", "1 h 20 min".
    static func duration(_ seconds: Double) -> String {
        if seconds < 60 { return "\(max(Int(seconds.rounded()), 1)) s" }
        let minutes = Int((seconds / 60).rounded())
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }

    private func chooseFileAndRender() {
        let format = state.finalRenderSettings.format
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format.contentType]
        let name = state.fileURL?.deletingPathExtension().lastPathComponent ?? "Foldscape"
        panel.nameFieldStringValue = name + "." + (format.contentType.preferredFilenameExtension ?? "png")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        state.startFinalRender(to: url)
    }
}
