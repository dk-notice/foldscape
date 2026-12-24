import SwiftUI

/// The current view's name and how to read its colours, in the bottom-left corner. For the
/// shaded view, also how far the picture has refined.
struct DebugViewKey: View {
    let view: DebugView
    let progress: RenderProgress
    var compact = false

    var body: some View {
        Group {
            if view == .shaded {
                Text(progressLine)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .font(.system(size: 11, design: .monospaced))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.regularMaterial, in: .capsule)
                    .overlay(Capsule().strokeBorder(.primary.opacity(0.12), lineWidth: 1))
                    .fixedSize(horizontal: true, vertical: false)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(view.name).bold()
                    Text(view.key).foregroundStyle(.secondary)
                    if let footnote = view.footnote {
                        Text(footnote).foregroundStyle(.secondary)
                    }
                    if progress.isPreparingShader {
                        Text(Self.preparingShader).foregroundStyle(.secondary)
                    }
                }
                .font(.system(size: 11, design: .monospaced))
                .padding(8)
                .background(.regularMaterial, in: .rect(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12), lineWidth: 1))
            }
        }
        .allowsHitTesting(false)  // drags over the key still reach the viewport
    }

    /// Shown while a new combination of shape options is compiled and the last picture stays up.
    static let preparingShader = "preparing shader…"

    /// "312 / 1024 samples · 18.4 ms per sample", "1024 samples · done", or
    /// "preview (50 % size) · 9.8 ms per frame · 60 fps" while something is changing (the size
    /// along each side; smaller on heavy scenes, `PreviewSize`). Compact mode drops filler words
    /// so the bottom HUD row never collides at 900×650.
    private var progressLine: String {
        if progress.isPreparingShader { return Self.preparingShader }
        let timeUnit = compact ? " ms" : (progress.isPreview ? " ms per frame" : " ms per sample")
        let time = progress.millisecondsPerSample.map {
            " · \($0.formatted(.number.precision(.fractionLength(1))))" + timeUnit
        } ?? ""
        if progress.isPreview {
            let rate = progress.framesPerSecond.map { " · \(Int($0.rounded())) fps" } ?? ""
            if progress.previewResolution != .auto {
                let tag = progress.previewResolution.name
                return (compact ? "preview \(tag)" : "preview (\(tag))") + time + rate
            }
            let size = Int((100 / progress.previewScale).rounded())
            return (compact ? "preview \(size)%" : "preview (\(size) % size)") + time + rate
        }
        if progress.isFinished {
            return (compact ? "\(progress.samples) · done" : "\(progress.samples) samples · done") + time
        }
        return (compact ? "\(progress.samples)/\(progress.target)" : "\(progress.samples) / \(progress.target) samples") + time
    }
}
