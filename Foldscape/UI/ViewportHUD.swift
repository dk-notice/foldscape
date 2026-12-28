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
                let isSelected = state.viewport.moveTarget == target
                let accent = activeAccent(for: target)
                Button {
                    state.viewport.moveTarget = target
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
            activeAccent(for: state.viewport.moveTarget)?.opacity(0.35) ?? .primary.opacity(0.14),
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

/// Shown while a Solo is on (the Light Stack, step 71b-2a): the picture then lacks every other
/// light, which must not be mistaken for the scene's own look. It stays until Solo ends; End
/// does that from here, so it also works with the inspector closed.
struct SoloBanner: View {
    let state: AppState

    var body: some View {
        if let name = state.soloName {
            HStack(spacing: 8) {
                Image(systemName: "s.square.fill")
                    .font(.caption)
                    .foregroundStyle(.yellow)
                Text("Solo: \(name) · preview only")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                Button("End") { state.viewport.soloedSource = nil }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.plain)
                    .foregroundStyle(.yellow)
                    .help("Show every light again")
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(.regularMaterial, in: .capsule)
            .overlay(Capsule().strokeBorder(.yellow.opacity(0.45), lineWidth: 1))
            .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }
}

/// Translucent banner shown while `Custom Camera` preview override is active, making it obvious
/// that orbiting/zooming is inspecting freely and won't overwrite animated Camera keys.
struct CustomCameraBanner: View {
    let state: AppState

    var body: some View {
        if state.usesCustomCamera {
            HStack(spacing: 8) {
                Image(systemName: "camera.viewfinder")
                    .font(.caption)
                    .foregroundStyle(.teal)
                Text("Custom Camera · animated camera preserved")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                Button("Return") {
                    FileMenu.afterEditing { state.setCustomCamera(false) }
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.plain)
                .foregroundStyle(.teal)
                .help("Return to the animated Camera track")
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(.regularMaterial, in: .capsule)
            .overlay(Capsule().strokeBorder(.teal.opacity(0.45), lineWidth: 1))
            .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }
}

/// Non-interactive floating thumbnail + change summary card displayed above the timeline strip
/// when hovering a key mark (`TimelineViewState.hoveredKey`, step 57a).
struct KeyThumbnailPreviewCard: View {
    let state: AppState
    let preview: TimelineViewState.HoveredKeyPreview

    private static let cardWidth: CGFloat = 176
    private static let thumbnailSize = SIMD2<Int>(160, 100)

    var body: some View {
        GeometryReader { geometry in
            let inset: CGFloat = 12
            let usableWidth = max(geometry.size.width - 2 * inset - Self.cardWidth, 0)
            let targetX = inset + preview.anchorXFraction * usableWidth
            VStack(alignment: .leading, spacing: 6) {
                SceneThumbnail(state: state, scene: preview.scene, size: Self.thumbnailSize, samples: 12)
                    .frame(width: Self.cardWidth - 16, height: 100)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(.primary.opacity(0.12), lineWidth: 1)
                    )
                HStack(spacing: 5) {
                    KeyMark(easing: preview.easing)
                        .fill(Color.accentColor)
                        .frame(width: 8, height: 8)
                    Text("\(preview.row.keyName) · \(TimelineRuler.label(preview.time)) s")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
                if !preview.summaryLines.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(preview.summaryLines.prefix(5).enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(8)
            .frame(width: Self.cardWidth, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.primary.opacity(0.16), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .offset(x: targetX, y: -44)
        }
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}

/// Compact top canvas HUD pill for Camera Memory Slots `[1–4]`: click an empty slot (or
/// Option-click / `⌃⌘1–4`) to save the current camera angle, click a filled slot (or press `1–4`)
/// to jump straight back to that angle without touching the fractal.
struct CameraSlotsPill: View {
    let state: AppState

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "camera.viewfinder")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.leading, 6)
                .padding(.trailing, 2)
                .accessibilityHidden(true)

            ForEach(0..<CameraSlots.count, id: \.self) { index in
                slotButton(index)
            }
        }
        .padding(.vertical, 2)
        .padding(.horizontal, 3)
        .background(.regularMaterial, in: .capsule)
        .overlay(Capsule().strokeBorder(.primary.opacity(0.14), lineWidth: 1))
        .shadow(color: .black.opacity(0.24), radius: 6, y: 2)
    }

    private func slotButton(_ index: Int) -> some View {
        let isFilled = state.cameraSlots[index] != nil
        let isActive = isFilled && state.cameraSlots.matches(state.shownScene.camera, at: index)
        let number = index + 1
        let textOpacity: Double = isActive ? 1.0 : (isFilled ? 0.85 : 0.45)
        let dotColor: Color = isActive ? .accentColor : (isFilled ? .primary.opacity(0.55) : .clear)
        let helpText = isFilled
            ? "Camera Slot \(number) (saved) — click or press \(number) to recall, Option-click or ⌃⌘\(number) to overwrite, right-click to clear."
            : "Camera Slot \(number) (empty) — click or press ⌃⌘\(number) to save current camera angle."
        let accessValue = isActive ? "Active" : (isFilled ? "Saved" : "Empty")

        return Button {
            let optionDown = NSEvent.modifierFlags.contains(.option)
            FileMenu.afterEditing { state.clickCameraSlot(index, overwrite: optionDown) }
        } label: {
            Text("\(number)")
                .font(.caption.monospacedDigit().weight(isFilled ? .semibold : .regular))
                .foregroundStyle(.primary.opacity(textOpacity))
                .frame(width: 22, height: 22)
                .overlay(alignment: .bottom) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 3.5, height: 3.5)
                        .padding(.bottom, 1.5)
                }
                .background {
                    if isActive {
                        Capsule().fill(.primary.opacity(0.18))
                    } else if isFilled {
                        Capsule().fill(.primary.opacity(0.07))
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help(helpText)
        .accessibilityLabel("Camera Slot \(number)")
        .accessibilityValue(accessValue)
        .contextMenu {
            Button("Recall Slot \(number)") {
                FileMenu.afterEditing { state.recallCameraSlot(index) }
            }
            .disabled(!isFilled)
            Button(isFilled ? "Update Slot \(number) with Current View" : "Save Current View to Slot \(number)") {
                FileMenu.afterEditing { state.saveCameraSlot(index) }
            }
            Divider()
            Button("Clear Slot \(number)", role: .destructive) {
                FileMenu.afterEditing { state.clearCameraSlot(index) }
            }
            .disabled(!isFilled)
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

            if !state.studio.snapshots.isEmpty {
                Divider()
                    .frame(height: 14)
                Button {
                    state.workspace.showsPinsStrip.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Text("\(state.studio.snapshots.count)")
                            .font(.caption.weight(.semibold).monospacedDigit())
                        Image(systemName: state.workspace.showsPinsStrip ? "chevron.down" : "chevron.up")
                            .font(.system(size: 8.5, weight: .semibold))
                    }
                    .foregroundStyle(state.workspace.showsPinsStrip ? .primary : .secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background {
                        if state.workspace.showsPinsStrip {
                            Capsule().fill(.primary.opacity(0.14))
                        }
                    }
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .help(state.workspace.showsPinsStrip
                      ? "Hide the bottom Pins strip (⌥⌘P)."
                      : "Show \(state.studio.snapshots.count) pinned snapshot\(state.studio.snapshots.count == 1 ? "" : "s") along the bottom (⌥⌘P).")
                .accessibilityLabel(state.workspace.showsPinsStrip ? "Hide Pins Strip" : "Show Pins Strip (\(state.studio.snapshots.count))")
            }
        }
        .background(.regularMaterial, in: .capsule)
        .overlay(Capsule().strokeBorder(.primary.opacity(0.14), lineWidth: 1))
        .shadow(color: .black.opacity(0.24), radius: 6, y: 2)
    }
}
