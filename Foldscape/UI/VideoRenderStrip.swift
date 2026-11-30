import AppKit
import SwiftUI

/// A strip at the top of the viewport while a video renders ("Video 1920 × 1080 · 12 of 240
/// frames done · 512 / 1024 samples · 1 h 20 min left", Stop After Frame, Stop Now), then how it ended
/// (Show in Finder) until closed. A movie format then shows "Making movie …" with Stop. The final render's strip (`FinalRenderStrip`) is its model.
struct VideoRenderStrip: View {
    let state: AppState

    var body: some View {
        Group {
            if let video = state.videoRender {
                running(video)
            } else if let outcome = state.videoRenderOutcome {
                finished(outcome)
            }
        }
        .font(.system(size: 11))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 6))
        .padding(10)
    }

    private func running(_ video: VideoRender) -> some View {
        HStack(spacing: 10) {
            ProgressView(value: video.fractionDone).frame(width: 140)
            Text(status(video)).monospacedDigit()
            if video.isMakingMovie {
                Button("Stop") { state.stopVideoRenderNow() }
                    .help("Stop making the movie. All the frames stay; render the same movie again to make it.")
            } else {
                Button("Stop After Frame") { state.stopVideoRender() }
                    .disabled(video.isStopping)
                    .help("Finish the frame under way, then stop. Render Video to the same place later to resume.")
                Button("Stop Now") { state.stopVideoRenderNow() }
                    .help("Stop at once. Finished frames stay in the folder; the frame under way is dropped.")
            }
        }
        .controlSize(.small)
        .onChange(of: video.fractionDone, initial: true) { DockProgress.show(video.fractionDone) }
    }

    private func status(_ video: VideoRender) -> String {
        if let encoded = video.framesEncoded, let movie = video.movie {
            var parts = ["Making movie “\(movie.lastPathComponent)”", "\(encoded) of \(video.frames.count) frames"]
            if let left = video.secondsLeft { parts.append(FinalRenderDialog.duration(left) + " left") }
            return parts.joined(separator: " · ")
        }
        var parts = ["Video \(video.width) × \(video.height)"]
        parts.append("\(video.framesFinished) of \(video.frames.count) frames done")
        if let render = video.current {
            parts.append("\(render.samplesDone) / \(render.targetSamples) samples")
            if video.isStopping {
                parts.append("finishing this frame")
            } else if render.isPaused {
                parts.append("paused while the window moves")
            } else if let left = video.secondsLeft {
                parts.append(FinalRenderDialog.duration(left) + " left")
            }
        }
        return parts.joined(separator: " · ")
    }

    private func finished(_ outcome: VideoRenderOutcome) -> some View {
        HStack(spacing: 10) {
            switch outcome {
            case .finished(let url, let frames):
                Text("Video rendered: \(frames) frames in “\(url.lastPathComponent)”")
                showInFinder(url)
            case .movieSaved(let url, let frames, let bytes, let framesKept):
                Text("Movie saved: “\(url.lastPathComponent)” (\(frames) frames, \(bytes.formatted(.byteCount(style: .file))))"
                     + (framesKept.map { ". Frames kept in “\($0.lastPathComponent)”" } ?? ""))
                showInFinder(url)
            case .stopped(let url, let done, let frames):
                Text("Video stopped: \(done) of \(frames) frames in “\(url.lastPathComponent)”. Render Video again into the same folder (or the same movie) to resume.")
                showInFinder(url)
            case .failed(let message, let url, let done, let frames):
                Text("Video render failed: \(message). \(done) of \(frames) frames are kept in “\(url.lastPathComponent)”; Render Video again into the same folder (or the same movie) to resume.")
                    .foregroundStyle(.red)
                showInFinder(url)
            }
            Button { state.videoRenderOutcome = nil } label: { Image(systemName: "xmark") }
                .buttonStyle(.borderless)
                .help("Close")
        }
        .controlSize(.small)
    }

    private func showInFinder(_ url: URL) -> some View {
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }
}
