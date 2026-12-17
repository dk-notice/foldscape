import SwiftUI

/// The current view's name and how to read its colours, in the bottom-left corner. For the
/// shaded view, also how far the picture has refined.
struct DebugViewKey: View {
    let view: DebugView
    let progress: RenderProgress

    var body: some View {
        Group {
            if view == .shaded {
                Text(progressLine)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .font(.system(size: 11, design: .monospaced))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.regularMaterial, in: .capsule)
                    .overlay(Capsule().strokeBorder(.primary.opacity(0.12), lineWidth: 1))
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(view.name).bold()
                    Text(view.key).foregroundStyle(.secondary)
                    if let footnote = view.footnote {
                        Text(footnote).foregroundStyle(.secondary)
                    }
                }
                .font(.system(size: 11, design: .monospaced))
                .padding(8)
                .background(.regularMaterial, in: .rect(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12), lineWidth: 1))
            }
        }
        .padding(10)
        .allowsHitTesting(false)  // drags over the key still reach the viewport
    }

    /// "312 / 1024 samples · 18.4 ms per sample", "1024 samples · done", or
    /// "preview (50 % size) · 9.8 ms per frame · 60 fps" while something is changing (the size
    /// along each side; smaller on heavy scenes, `PreviewSize`).
    private var progressLine: String {
        let time = progress.millisecondsPerSample.map {
            " · \($0.formatted(.number.precision(.fractionLength(1)))) ms per "
                + (progress.isPreview ? "frame" : "sample")
        } ?? ""
        if progress.isPreview {
            let rate = progress.framesPerSecond.map { " · \(Int($0.rounded())) fps" } ?? ""
            let size = Int((100 / progress.previewScale).rounded())
            return "preview (\(size) % size)" + time + rate
        }
        if progress.isFinished { return "\(progress.samples) samples · done" + time }
        return "\(progress.samples) / \(progress.target) samples" + time
    }
}
