import SwiftUI

/// Translucent top-center canvas HUD pill choosing what a plain drag in the viewport moves
/// (Camera, Light, or Fractal). Keeps the top toolbar uncluttered while staying one click away,
/// and tints clearly when outside Camera mode so Light / Fractal drags are never a surprise.
struct MoveTargetPill: View {
    @Bindable var state: AppState

    /// Short name of the currently picked light shown inside the Light mode pill.
    private var activeLightTag: String {
        let shown = state.shownLight
        if state.scene.lighting.light(shown)?.kind == .headlight { return "Headlight" }
        return shown.shortName
    }

    private func activeFill(for target: MoveTarget) -> Color {
        switch target {
        case .camera: .primary.opacity(0.16)
        case .light: .orange.opacity(0.28)
        case .fractal: .teal.opacity(0.28)
        }
    }

    private func activeAccent(for target: MoveTarget) -> Color? {
        switch target {
        case .camera: nil
        case .light: .orange
        case .fractal: .teal
        }
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(MoveTarget.allCases, id: \.self) { target in
                let isSelected = state.moveTarget == target
                let accent = activeAccent(for: target)
                Button {
                    state.moveTarget = target
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: target.systemImage)
                            .foregroundStyle(isSelected ? (accent ?? .primary) : .secondary)
                        Text(target == .light && isSelected ? "Light · \(activeLightTag)" : target.name)
                            .foregroundStyle(isSelected ? .primary : .secondary)
                    }
                    .font(.caption.weight(isSelected ? .semibold : .medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background {
                        if isSelected {
                            Capsule().fill(activeFill(for: target))
                        }
                    }
                    .overlay {
                        if isSelected, let accent {
                            Capsule().strokeBorder(accent.opacity(0.55), lineWidth: 1)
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
        .overlay(Capsule().strokeBorder(
            activeAccent(for: state.moveTarget)?.opacity(0.35) ?? .primary.opacity(0.14),
            lineWidth: 1
        ))
        .shadow(color: .black.opacity(0.28), radius: 8, y: 2)
        .help("What a drag in the picture moves: the camera, the light picked in the Light tab, or the fractal (Shift-drag slides it). Option-drag always moves that light.")
    }
}

/// Subtle viewport perimeter hairline shown only while `Move` is set to Light (warm amber) or
/// Fractal (cool teal) so non-Camera drag modes stay obvious in peripheral vision.
struct ViewportModeBorder: View {
    let moveTarget: MoveTarget

    private var tint: Color? {
        switch moveTarget {
        case .camera: nil
        case .light: .orange.opacity(0.42)
        case .fractal: .teal.opacity(0.42)
        }
    }

    var body: some View {
        if let tint {
            Rectangle()
                .strokeBorder(tint, lineWidth: 1.5)
                .allowsHitTesting(false)
        }
    }
}

/// Brief translucent notice banner beneath the Move pill (e.g. when trying to drag a Headlight).
struct ViewportNoticeBanner: View {
    let message: String?

    var body: some View {
        if let message {
            HStack(spacing: 6) {
                Image(systemName: "info.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                Text(message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(.regularMaterial, in: .capsule)
            .overlay(Capsule().strokeBorder(.orange.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
            .allowsHitTesting(false)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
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
