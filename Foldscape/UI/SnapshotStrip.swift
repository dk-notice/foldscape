import SwiftUI

/// Compact horizontal strip of session-pinned snapshots (`⌘B`). Shown above the Mixer/Timeline
/// once at least one snapshot is pinned. Click any thumbnail to jump back, or send snapshots to
/// Mixer A/B or the Timeline in one click.
struct SnapshotStrip: View {
    let state: AppState

    private let tileSize = SIMD2<Int>(84, 63)

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text("Pins")
                        .font(.headline)
                    Text("\(state.snapshots.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 4) {
                    Button("Pin", systemImage: "pin") {
                        FileMenu.afterEditing { state.pinSnapshot() }
                    }
                    .labelStyle(.iconOnly)
                    .help("Pin the current picture as a snapshot (⌘B).")

                    if state.snapshots.count >= 2 {
                        Button("Mix Last 2") {
                            FileMenu.afterEditing {
                                let pair = state.snapshots.suffix(2)
                                if let first = pair.first, let last = pair.last {
                                    state.sendSnapshotsToMixer(a: first, b: last)
                                }
                            }
                        }
                        .help("Send your last two pinned snapshots to Mixer A and B at 50 %.")
                    }

                    Button("Clear", systemImage: "trash") {
                        state.clearSnapshots()
                    }
                    .labelStyle(.iconOnly)
                    .help("Clear all pinned snapshots from this session.")
                }
            }
            .controlSize(.small)

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(state.snapshots) { snapshot in
                        snapshotTile(snapshot)
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.bar)
    }

    private func snapshotTile(_ snapshot: Snapshot) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Button {
                FileMenu.afterEditing { state.loadSnapshot(snapshot) }
            } label: {
                SceneThumbnail(state: state, scene: snapshot.scene, size: tileSize)
                    .frame(width: 84, height: 63)
                    .clipShape(.rect(cornerRadius: 5))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(.primary.opacity(0.14), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .overlay(alignment: .topTrailing) {
                Button("Remove \(snapshot.name)", systemImage: "xmark.circle.fill") {
                    state.removeSnapshot(id: snapshot.id)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .background(.ultraThinMaterial, in: .circle)
                .padding(3)
                .help("Remove \(snapshot.name).")
            }
            .contextMenu {
                Button("Jump to Snapshot") {
                    FileMenu.afterEditing { state.loadSnapshot(snapshot) }
                }
                Button("Put in Mixer B") {
                    FileMenu.afterEditing {
                        state.fillMixerB(named: snapshot.name, from: snapshot.scene, actionName: "Put Snapshot in B")
                        state.showsMixer = true
                    }
                }
                let others = state.snapshots.filter { $0.id != snapshot.id }
                if !others.isEmpty {
                    Menu("Mix A/B With") {
                        ForEach(others) { other in
                            Button("\(snapshot.name) → \(other.name)") {
                                FileMenu.afterEditing { state.sendSnapshotsToMixer(a: snapshot, b: other) }
                            }
                        }
                    }
                }
                Button("Add as Timeline Key") {
                    FileMenu.afterEditing { state.addSnapshotToTimeline(snapshot) }
                }
                Divider()
                Button("Save as Preset…") {
                    FileMenu.afterEditing {
                        PresetsMenu.saveAsPreset(state: state, scene: snapshot.scene, suggestedName: snapshot.name)
                    }
                }
                Button("Remove", role: .destructive) {
                    state.removeSnapshot(id: snapshot.id)
                }
            }
            HStack(spacing: 4) {
                Text(snapshot.name)
                    .font(.caption2)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Button("B") {
                    FileMenu.afterEditing {
                        state.fillMixerB(named: snapshot.name, from: snapshot.scene, actionName: "Put Snapshot in B")
                        state.showsMixer = true
                    }
                }
                .font(.system(size: 9, weight: .semibold))
                .buttonStyle(.borderless)
                .help("Put \(snapshot.name) into Mixer B.")
                .accessibilityLabel("Put \(snapshot.name) in Mixer B")
                Button("+Key") {
                    FileMenu.afterEditing { state.addSnapshotToTimeline(snapshot) }
                }
                .font(.system(size: 9, weight: .semibold))
                .buttonStyle(.borderless)
                .help("Append \(snapshot.name) as a new key on the Timeline.")
                .accessibilityLabel("Add \(snapshot.name) to Timeline")
            }
            .frame(width: 84)
        }
        .help("Click to jump back to \(snapshot.name). Right-click to pair into Mixer A/B, add to Timeline, or save as a preset.")
    }
}
