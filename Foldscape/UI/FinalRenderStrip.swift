import AppKit
import SwiftUI

/// A strip at the top of the viewport while a final render runs ("312 / 1024 samples ·
/// 1 min left", Stop & Save, Cancel), then how it ended (Show in Finder) until closed.
struct FinalRenderStrip: View {
    let state: AppState

    var body: some View {
        Group {
            if let render = state.finalRender {
                running(render)
            } else if let outcome = state.finalRenderOutcome {
                finished(outcome)
            }
        }
        .font(.system(size: 11))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 6))
        .padding(10)
    }

    private func running(_ render: FinalRender) -> some View {
        HStack(spacing: 10) {
            ProgressView(value: render.fractionDone).frame(width: 140)
            Text(status(render)).monospacedDigit()
            Button("Stop & Save") { state.stopFinalRender() }
                .disabled(render.isStopping || state.isSavingFinalRender)
                .help("Finish the sample under way, then save what's done.")
            Button("Cancel") { state.cancelFinalRender() }
                .disabled(state.isSavingFinalRender)
                .help("Stop without saving.")
        }
        .controlSize(.small)
        .onChange(of: render.samplesDone, initial: true) { DockProgress.show(render.fractionDone) }
    }

    private func status(_ render: FinalRender) -> String {
        let size = "\(render.width) × \(render.height)"
        if state.isSavingFinalRender { return "Final render \(size) · saving…" }
        let samples = "\(render.samplesDone) / \(render.targetSamples) samples"
        if render.isStopping { return "Final render \(size) · \(samples) · finishing this sample" }
        if render.isPaused { return "Final render \(size) · \(samples) · paused while the window moves" }
        let left = render.secondsLeft.map { " · " + FinalRenderDialog.duration($0) + " left" } ?? ""
        return "Final render \(size) · \(samples)\(left)"
    }

    private func finished(_ outcome: FinalRenderOutcome) -> some View {
        HStack(spacing: 10) {
            switch outcome {
            case .saved(let url):
                Text("Saved “\(url.lastPathComponent)”")
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            case .failed(let message):
                Text("Final render failed: \(message)").foregroundStyle(.red)
                if state.unsavedFinalRender != nil {
                    Button("Save as PNG 16-bit…") { FileMenu.afterEditing { state.saveUnsavedFinalRenderAsPNG() } }
                        .disabled(state.isSavingFinalRender)
                }
            }
            Button {
                state.finalRenderOutcome = nil
                state.unsavedFinalRender = nil  // closing gives up the kept render (and its memory)
            } label: { Image(systemName: "xmark") }
                .buttonStyle(.borderless)
                .help("Close")
        }
        .controlSize(.small)
    }
}
