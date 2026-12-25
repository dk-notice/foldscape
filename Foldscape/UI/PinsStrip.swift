import SwiftUI

/// Collapsible bottom filmstrip of session-pinned snapshots (`⌘B`, toggle with `⌥⌘P`).
/// Appears automatically the moment a snapshot is pinned so users immediately see where their
/// pin landed, and hides cleanly when dismissed or when the last pin is removed.
struct PinsStrip: View {
    let state: AppState

    var body: some View {
        HStack(spacing: 10) {
            controlsColumn
            Divider()
                .frame(height: 62)

            if state.studio.snapshots.isEmpty {
                Text("No pins yet. Click Pin on the canvas or press ⌘B to bookmark the current picture.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 8) {
                            ForEach(state.studio.snapshots) { snapshot in
                                snapshotCard(snapshot)
                                    .id(snapshot.id)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .onChange(of: state.studio.snapshots.last?.id) { _, newest in
                        guard let newest else { return }
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(newest, anchor: .trailing)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .frame(height: 86)
        .background(.bar)
    }

    private var controlsColumn: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(state.studio.snapshots.isEmpty ? "Pins" : "Pins (\(state.studio.snapshots.count))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Button("Hide Pins", systemImage: "xmark") {
                    state.workspace.showsPinsStrip = false
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .help("Hide the Pins strip (⌥⌘P). Your pinned snapshots stay saved for this session.")
            }

            HStack(spacing: 5) {
                Button("Mix Last 2") {
                    FileMenu.afterEditing {
                        let pair = state.studio.snapshots.suffix(2)
                        guard pair.count == 2, let first = pair.first, let last = pair.last else { return }
                        state.sendSnapshotsToMixer(a: first, b: last)
                    }
                }
                .disabled(state.studio.snapshots.count < 2)
                .help("Send your last two pinned snapshots to Mixer A and B at 50 %.")

                Button("To Timeline") {
                    FileMenu.afterEditing {
                        state.addAllSnapshotsToTimeline()
                    }
                }
                .disabled(state.studio.snapshots.isEmpty)
                .help("Append every pinned snapshot as sequential Timeline keys (one undo step).")

                Button("Clear", systemImage: "trash") {
                    state.clearSnapshots()
                }
                .labelStyle(.iconOnly)
                .disabled(state.studio.snapshots.isEmpty)
                .help("Clear all pinned snapshots from this session.")
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func snapshotCard(_ snapshot: Snapshot) -> some View {
        HStack(spacing: 7) {
            Button {
                FileMenu.afterEditing { state.loadSnapshot(snapshot) }
            } label: {
                SceneThumbnail(state: state, scene: snapshot.scene)
                    .frame(width: 76, height: 57)
                    .clipShape(.rect(cornerRadius: 5))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(.primary.opacity(0.14), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Load \(snapshot.name)")

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Button {
                        FileMenu.afterEditing { state.loadSnapshot(snapshot) }
                    } label: {
                        Text(snapshot.name)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 2)

                    Button("Remove \(snapshot.name)", systemImage: "xmark") {
                        state.removeSnapshot(id: snapshot.id)
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .help("Remove \(snapshot.name).")
                }

                HStack(spacing: 4) {
                    Button("→ B") {
                        FileMenu.afterEditing {
                            state.fillMixerB(named: snapshot.name, from: snapshot.scene, actionName: "Put Snapshot in B")
                            state.workspace.showsMixer = true
                        }
                    }
                    .help("Put \(snapshot.name) into Mixer B.")
                    .accessibilityLabel("Put \(snapshot.name) in Mixer B")

                    Button("+Key") {
                        FileMenu.afterEditing { state.addSnapshotToTimeline(snapshot) }
                    }
                    .help("Append \(snapshot.name) as a new key on the Timeline.")
                    .accessibilityLabel("Add \(snapshot.name) to Timeline")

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
        .padding(5)
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 7))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(.primary.opacity(0.1), lineWidth: 1)
        )
        .contentShape(.rect(cornerRadius: 7))
        .contextMenu {
            Button("Jump to Snapshot") {
                FileMenu.afterEditing { state.loadSnapshot(snapshot) }
            }
            Button("Put in Mixer B") {
                FileMenu.afterEditing {
                    state.fillMixerB(named: snapshot.name, from: snapshot.scene, actionName: "Put Snapshot in B")
                    state.workspace.showsMixer = true
                }
            }
            let others = state.studio.snapshots.filter { $0.id != snapshot.id }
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
