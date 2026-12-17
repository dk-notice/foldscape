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

/// Translucent bottom-right canvas HUD pill to bookmark the current picture into the session's
/// pinned snapshots (`⌘B`).
struct PinSnapshotPill: View {
    let state: AppState

    var body: some View {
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
        .background(.regularMaterial, in: .capsule)
        .overlay(Capsule().strokeBorder(.primary.opacity(0.14), lineWidth: 1))
        .shadow(color: .black.opacity(0.24), radius: 6, y: 2)
        .help("Pin the current picture as a visual snapshot bookmark (⌘B).")
        .accessibilityLabel("Pin Snapshot")
    }
}
