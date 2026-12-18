import SwiftUI

/// Translucent top-center canvas HUD pill choosing what a plain drag in the viewport moves
/// (Camera, Light, or Fractal). Keeps the top toolbar uncluttered while staying one click away.
struct MoveTargetPill: View {
    @Bindable var state: AppState

    var body: some View {
        HStack(spacing: 2) {
            ForEach(MoveTarget.allCases, id: \.self) { target in
                let isSelected = state.moveTarget == target
                Button {
                    state.moveTarget = target
                } label: {
                    Label(target.name, systemImage: target.systemImage)
                        .font(.caption.weight(isSelected ? .semibold : .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .background {
                            if isSelected {
                                Capsule().fill(.primary.opacity(0.16))
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(target.name)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(.regularMaterial, in: .capsule)
        .overlay(Capsule().strokeBorder(.primary.opacity(0.14), lineWidth: 1))
        .shadow(color: .black.opacity(0.28), radius: 8, y: 2)
        .help("What a drag in the picture moves: the camera, the light picked in the Light tab, or the fractal (Shift-drag slides it). Option-drag always moves that light.")
    }
}

/// Translucent bottom-right canvas HUD pill to bookmark the current picture (`⌘B`) and, once
/// pins exist, toggle the bottom Pins strip (`⌥⌘P`) in one click.
struct PinSnapshotPill: View {
    let state: AppState

    var body: some View {
        HStack(spacing: 0) {
            Button {
                FileMenu.afterEditing { state.pinSnapshot() }
            } label: {
                Label("Pin", systemImage: "pin")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .help("Pin the current picture as a visual snapshot bookmark (⌘B).")
            .accessibilityLabel("Pin Snapshot")

            if !state.snapshots.isEmpty {
                Divider()
                    .frame(height: 14)
                Button {
                    state.showsPinsStrip.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Text("\(state.snapshots.count)")
                            .font(.caption.weight(.semibold).monospacedDigit())
                        Image(systemName: state.showsPinsStrip ? "chevron.down" : "chevron.up")
                            .font(.system(size: 8.5, weight: .semibold))
                    }
                    .foregroundStyle(state.showsPinsStrip ? .primary : .secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background {
                        if state.showsPinsStrip {
                            Capsule().fill(.primary.opacity(0.14))
                        }
                    }
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .help(state.showsPinsStrip
                      ? "Hide the bottom Pins strip (⌥⌘P)."
                      : "Show \(state.snapshots.count) pinned snapshot\(state.snapshots.count == 1 ? "" : "s") along the bottom (⌥⌘P).")
                .accessibilityLabel(state.showsPinsStrip ? "Hide Pins Strip" : "Show Pins Strip (\(state.snapshots.count))")
            }
        }
        .background(.regularMaterial, in: .capsule)
        .overlay(Capsule().strokeBorder(.primary.opacity(0.14), lineWidth: 1))
        .shadow(color: .black.opacity(0.24), radius: 6, y: 2)
    }
}
