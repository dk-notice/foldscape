import SwiftUI

/// The current view's name and how to read its colours, in the bottom-left corner. For the
/// shaded view, also how far the picture has refined.
struct DebugViewKey: View {
    let view: DebugView
    let progress: RenderProgress

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(view.name).bold()
            Text(view.key).foregroundStyle(.secondary)
            if let footnote = view.footnote {
                Text(footnote).foregroundStyle(.secondary)
            }
            if view == .shaded {
                Text(progressLine).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .font(.system(size: 11, design: .monospaced))
        .padding(8)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 6))
        .padding(10)
        .allowsHitTesting(false)  // drags over the key still reach the viewport
    }

    /// "312 / 1024 samples · 18.4 ms per sample", or "1024 samples · done".
    private var progressLine: String {
        let time = progress.millisecondsPerSample.map {
            " · \($0.formatted(.number.precision(.fractionLength(1)))) ms per sample"
        } ?? ""
        if progress.isFinished { return "\(progress.samples) samples · done" + time }
        return "\(progress.samples) / \(progress.target) samples" + time
    }
}
