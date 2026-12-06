import SwiftUI

/// ◀ ◆ ▶ on an inspector section's heading (step 40b, from Premiere's and After Effects' key
/// navigator beside each setting): ◀ and ▶ jump to the section's track's key before or after the
/// cursor; ◆ is filled while the cursor is on one of its keys, and hollow it adds one there. A
/// filled ◆ does nothing: Delete Key deletes, so a misclick can't lose a key (owner, 2026-12-05).
/// Shown only while the track has keys, so the headings of tracks that don't move stay plain.
struct SectionKeys: View {
    let track: Track.Name
    let state: AppState

    var body: some View {
        let timeline = state.timeline
        if !timeline.track(track).keys.isEmpty {
            // One pass over the track's own keys: the inspector redraws at drag rate.
            let time = state.currentTime, playing = state.isPlaying, half = Timeline.minimumGap / 2
            let times = timeline.track(track).keys.map(\.time)
            let onKey = times.contains { abs($0 - time) <= half }
            let before = times.contains { $0 < time - half }
            let after = times.contains { $0 > time + half }
            HStack(spacing: 2) {
                button("arrowtriangle.left.fill", help: "Go to the \(track.title) track's key before the cursor.",
                       label: "Previous \(track.title) key") {
                    // A half-typed number goes into the key it was typed at, before the move.
                    FileMenu.afterEditing { state.goToKey(of: track, forward: false) }
                }
                .disabled(!before || playing)
                if onKey {
                    Image(systemName: "diamond.fill")
                        .foregroundStyle(.tint)
                        .frame(width: 16, height: 16)
                        .help("The cursor is on a \(track.title) key.")
                        .accessibilityLabel("On a \(track.title) key")
                } else {
                    button("diamond", help: "Add a \(track.title) key at the cursor.",
                           label: "Add \(track.title) key") {
                        FileMenu.afterEditing { state.addKey(of: track) }
                    }
                    .disabled(!state.canAddKey(in: .track(track)))
                }
                button("arrowtriangle.right.fill", help: "Go to the \(track.title) track's key after the cursor.",
                       label: "Next \(track.title) key") {
                    FileMenu.afterEditing { state.goToKey(of: track, forward: true) }
                }
                .disabled(!after || playing)
            }
            .font(.system(size: 9))
        }
    }

    private func button(_ symbol: String, help: String, label: String,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 16, height: 16)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .help(help)
        .accessibilityLabel(label)
    }
}
