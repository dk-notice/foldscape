import AppKit
import SwiftUI

// What the final render's strip and the video's strip share. They stack at the top of the picture
// (a finished render's note can sit above a running video), so they must look the same.

extension View {
    /// A render strip's frame: small text on a rounded material, inset from the picture's edge.
    func renderStrip() -> some View {
        font(.system(size: 11))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 6))
            .padding(10)
    }
}

/// Shows a finished render (an image, a movie or the frames' folder) in Finder.
struct ShowInFinderButton: View {
    let url: URL

    var body: some View {
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }
}

/// The × that closes a finished render's note.
struct RenderStripCloseButton: View {
    let action: () -> Void

    var body: some View {
        Button("Close", systemImage: "xmark", action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .help("Close")
    }
}
