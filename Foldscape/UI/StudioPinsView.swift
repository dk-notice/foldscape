import SwiftUI

/// Docked session bookmarks shelf inside the Studio Drawer (`Pins` tab, `⌘B`). Keeps pinned
/// snapshots out of the viewport's vertical space while making it one click to jump back, pair
/// two pins into Mixer A/B, send pins to the Timeline, or promote one to a saved user preset.
struct StudioPinsView: View {
    let state: AppState

    private let tileSize = ThumbnailRenderer.defaultSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            batchActions

            if state.snapshots.isEmpty {
                emptyState
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(state.snapshots) { snapshot in
                        snapshotRow(snapshot)
                    }
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text("Pinned Snapshots")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Button("Pin", systemImage: "pin") {
                FileMenu.afterEditing { state.pinSnapshot() }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Pin the current picture as a visual snapshot bookmark (⌘B).")

            Button("Clear", systemImage: "trash") {
                state.clearSnapshots()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(state.snapshots.isEmpty)
            .help("Clear all pinned snapshots from this session.")
        }
    }

    private var batchActions: some View {
        HStack(spacing: 6) {
            Button {
                FileMenu.afterEditing {
                    let pair = state.snapshots.suffix(2)
                    if let first = pair.first, let last = pair.last {
                        state.sendSnapshotsToMixer(a: first, b: last)
                    }
                }
            } label: {
                Text("Mix Last 2")
                    .frame(maxWidth: .infinity)
            }
            .disabled(state.snapshots.count < 2)
            .help("Send your last two pinned snapshots to Mixer A and B at 50 %.")

            Button {
                FileMenu.afterEditing {
                    state.addAllSnapshotsToTimeline()
                }
            } label: {
                Text("To Timeline")
                    .frame(maxWidth: .infinity)
            }
            .disabled(state.snapshots.isEmpty)
            .help("Append every pinned snapshot as sequential Timeline keys (one undo step).")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("No pins yet")
                .font(.callout.weight(.medium))
                .foregroundStyle(.primary)
            Text("Press ⌘B or click Pin on the canvas to bookmark happy accidents for this session. Pins can be mixed A↔B, added to the Timeline, or saved as presets.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func snapshotRow(_ snapshot: Snapshot) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Button {
                FileMenu.afterEditing { state.loadSnapshot(snapshot) }
            } label: {
                SceneThumbnail(state: state, scene: snapshot.scene, size: tileSize)
                    .frame(width: 76, height: 57)
                    .clipShape(.rect(cornerRadius: 5))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(.primary.opacity(0.14), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Button {
                        FileMenu.afterEditing { state.loadSnapshot(snapshot) }
                    } label: {
                        Text(snapshot.name)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 0)

                    Button("Remove \(snapshot.name)", systemImage: "xmark") {
                        state.removeSnapshot(id: snapshot.id)
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .help("Remove \(snapshot.name).")
                }

                HStack(spacing: 6) {
                    Button("→ B") {
                        FileMenu.afterEditing {
                            state.fillMixerB(named: snapshot.name, from: snapshot.scene, actionName: "Put Snapshot in B")
                            state.showsMixer = true
                        }
                    }
                    .help("Put \(snapshot.name) into Mixer B.")
                    .accessibilityLabel("Put \(snapshot.name) in Mixer B")

                    Button("+Key") {
                        FileMenu.afterEditing { state.addSnapshotToTimeline(snapshot) }
                    }
                    .help("Append \(snapshot.name) as a new key on the Timeline.")
                    .accessibilityLabel("Add \(snapshot.name) to Timeline")

                    Spacer(minLength: 0)

                    Button("Save Preset", systemImage: "square.and.arrow.down") {
                        FileMenu.afterEditing {
                            PresetsMenu.saveAsPreset(state: state, scene: snapshot.scene, suggestedName: snapshot.name)
                        }
                    }
                    .labelStyle(.iconOnly)
                    .help("Save \(snapshot.name) as a permanent user preset…")
                }
                .font(.caption2.weight(.medium))
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
        }
        .padding(6)
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.primary.opacity(0.1), lineWidth: 1)
        )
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
        .help("Click to jump back to \(snapshot.name). Right-click to pair into Mixer A/B, add to Timeline, or save as a preset.")
    }
}
