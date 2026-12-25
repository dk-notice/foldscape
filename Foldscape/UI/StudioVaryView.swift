import SwiftUI

/// Docked 3×3 visual exploration grid inside the Studio Drawer (`Vary` tab, `⌥⌘V`): shows the
/// current scene in the center surrounded by 8 camera-safe mutations (Shape, Surface, or Light at
/// Gentle / Medium / Wild strength) right beside the live canvas. Clicking any surrounding tile
/// applies it as one undo step and rolls 8 fresh neighbors around the new center.
struct StudioVaryView: View {
    @Bindable var state: AppState

    private let tileSize = ThumbnailRenderer.defaultSize
    private let columns = [
        GridItem(.flexible(minimum: 72), spacing: 6),
        GridItem(.flexible(minimum: 72), spacing: 6),
        GridItem(.flexible(minimum: 72), spacing: 6),
    ]

    /// Safe variations resolved asynchronously through the GPU probes so no tile starts inside the
    /// fractal (red), thins out into nothing at Retina detail, or renders pitch black. Failed slots
    /// stay `nil` and render as empty, non-clickable tiles.
    @State private var resolvedVariants: [SceneModel?]?
    @State private var resolvedKey: VariationsKey?
    /// Snapshot of End A and any active Mixer blend captured when an Inspector slider drag starts,
    /// keeping all nine tiles steady across Shape, Surface, and Light scopes until the drag finishes.
    @State private var frozenDragBase: (scene: SceneModel, mixer: Mixer?)?

    private struct VariationsKey: Equatable {
        var scope: Mutation.Scope
        var scene: SceneModel
        var mixer: Mixer?
        var strength: Mutation.Strength
        var seed: UInt64
        var isReady: Bool
        var isEditingDrag: Bool
    }

    private func currentLiveBase() -> (scene: SceneModel, mixer: Mixer?) {
        var baseScene = state.scene
        baseScene.camera = state.activeViewportCamera
        return (baseScene, state.activeViewportMixer)
    }

    var body: some View {
        let activeBase = state.isEditingDrag ? (frozenDragBase ?? currentLiveBase()) : currentLiveBase()
        let base = activeBase.scene
        let activeMixer = activeBase.mixer
        let display: (SceneModel) -> SceneModel = { candidate in
            activeMixer?.applied(to: candidate) ?? candidate
        }
        let scope = state.studio.variationsScope
        let strength = state.studio.mutationStrength
        let seed = state.studio.variationsSeed
        // Read unconditionally so SwiftUI registers an observation dependency before `MetalViewport`
        // wires the `@ObservationIgnored` resolver closures.
        let isReady = state.isThumbnailRendererReady
        let hasResolver = state.resolveVariations != nil
        let key: VariationsKey? = hasResolver
            ? VariationsKey(
                scope: scope,
                scene: base,
                mixer: activeMixer,
                strength: strength,
                seed: seed,
                isReady: isReady,
                isEditingDrag: state.isEditingDrag
            )
            : nil
        let variants: [SceneModel?]? = {
            guard let key else {
                return Mutation.variations(of: base, scope: scope, strength: strength, baseSeed: seed, count: 8)
                    .map(Optional.some)
            }
            if resolvedKey == key {
                return resolvedVariants
            }
            // Keep showing the previous resolved set during an active slider drag so the grid
            // doesn't flash spinners while scrubbing the Inspector.
            if state.isEditingDrag {
                return resolvedVariants
            }
            return nil
        }()

        VStack(alignment: .leading, spacing: 10) {
            controlsHeader

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(0..<9, id: \.self) { slot in
                    if slot == 4 {
                        centerTile(display(base))
                    } else {
                        let variantIndex = slot < 4 ? slot : slot - 1
                        if let variants, variantIndex < variants.count {
                            if let variant = variants[variantIndex] {
                                variantTile(variant, preview: display(variant), baseCamera: base.camera,
                                            number: variantIndex + 1)
                            } else {
                                emptyVariantTile
                            }
                        } else {
                            resolvingTile
                        }
                    }
                }
            }

            Text("Click any neighbor to adopt it and roll 8 fresh variations. Undo (⌘Z) steps back.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: state.isEditingDrag) { _, dragging in
            frozenDragBase = dragging ? currentLiveBase() : nil
        }
        .task(id: key) {
            guard let key, !key.isEditingDrag, resolvedKey != key else { return }
            // Coalesce rapid non-drag edits (e.g. stepping Iterations) while keeping Roll Again,
            // Scope/Strength switches, and initial open instantaneous.
            if let prev = resolvedKey, prev.scope == key.scope, prev.seed == key.seed, prev.strength == key.strength {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { return }
            }
            guard let resolveVariations = state.resolveVariations else { return }
            let shownTransform: (@Sendable (SceneModel) -> SceneModel)? = key.mixer.map { active in
                { @Sendable candidate in active.applied(to: candidate) }
            }
            let resolved = await resolveVariations(key.scope, key.scene, key.strength, key.seed, 8,
                                                   state.viewport.aspect, shownTransform)
            guard !Task.isCancelled, let resolved else { return }
            resolvedVariants = resolved
            resolvedKey = key
        }
    }

    private var controlsHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("3×3 Variations")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Undo", systemImage: "arrow.uturn.backward") {
                    FileMenu.afterEditing { state.jumpToUndoHistory(index: state.undoHistory.currentIndex - 1) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!state.undoHistory.canUndo)
                .help("Undo the last variation or scene change (⌘Z).")

                Button("Roll Again", systemImage: "dice") {
                    state.studio.rerollVariations()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Generate 8 new variations around the current center scene.")
            }

            segmentedRow(
                options: Mutation.Scope.allCases,
                selection: state.studio.variationsScope,
                label: \.name,
                help: "Which part of the scene to vary. Camera framing and untouched parts stay fixed."
            ) { state.studio.variationsScope = $0 }

            segmentedRow(
                options: Mutation.Strength.allCases,
                selection: state.studio.mutationStrength,
                label: \.name,
                help: "How far each variation moves from the center scene."
            ) { state.studio.mutationStrength = $0 }
        }
    }

    /// Full-width Darkroom segmented bar matching the drawer's tab bar so Scope and Strength align
    /// flush with the 3×3 grid beneath them.
    private func segmentedRow<Option: Hashable>(
        options: [Option],
        selection: Option,
        label: KeyPath<Option, String>,
        help: String,
        onSelect: @escaping (Option) -> Void
    ) -> some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    onSelect(option)
                } label: {
                    Text(option[keyPath: label])
                        .font(.caption.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(.primary.opacity(0.16))
                            }
                        }
                        .contentShape(.rect(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 7))
        .help(help)
    }

    private var resolvingTile: some View {
        ZStack {
            Rectangle().fill(.black.opacity(0.28))
            ProgressView()
                .controlSize(.mini)
                .opacity(0.5)
        }
        .aspectRatio(CGFloat(tileSize.x) / CGFloat(max(tileSize.y, 1)), contentMode: .fit)
        .clipShape(.rect(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(.primary.opacity(0.14), lineWidth: 1)
        )
    }

    private var emptyVariantTile: some View {
        Rectangle()
            .fill(.primary.opacity(0.04))
            .aspectRatio(CGFloat(tileSize.x) / CGFloat(max(tileSize.y, 1)), contentMode: .fit)
            .clipShape(.rect(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(.primary.opacity(0.1), lineWidth: 1)
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func centerTile(_ scene: SceneModel) -> some View {
        SceneThumbnail(state: state, scene: scene, size: tileSize, debounce: .milliseconds(180))
            .clipShape(.rect(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(.tint, lineWidth: 2)
            )
            .overlay(alignment: .bottomLeading) {
                Text("Current")
                    .font(.system(size: 9, weight: .semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(.ultraThinMaterial, in: .capsule)
                    .padding(4)
            }
            .help("Your current scene. Click any surrounding tile to steer toward it.")
    }

    private func variantTile(_ variant: SceneModel, preview: SceneModel, baseCamera: OrbitCamera,
                             number: Int) -> some View {
        VaryTile(state: state, variant: variant, preview: preview, baseCamera: baseCamera,
                 number: number, tileSize: tileSize)
    }
}

/// One surrounding tile in the 3×3 Variations grid. Keeps hover state local so moving across the
/// grid reveals `Pin` and `B` badges smoothly without invalidating unrelated views.
private struct VaryTile: View {
    let state: AppState
    let variant: SceneModel
    let preview: SceneModel
    let baseCamera: OrbitCamera
    let number: Int
    let tileSize: SIMD2<Int>

    @State private var isHovering = false

    var body: some View {
        Button {
            FileMenu.afterEditing {
                state.applyVariation(variant, scope: state.studio.variationsScope, baseCamera: baseCamera)
                state.studio.rerollVariations()
            }
        } label: {
            SceneThumbnail(state: state, scene: preview, size: tileSize)
                .clipShape(.rect(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(.primary.opacity(isHovering ? 0.3 : 0.14), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 3) {
                Button("Pin", systemImage: "pin") {
                    state.pinSnapshot(preview)
                }
                .labelStyle(.iconOnly)
                .font(.system(size: 9, weight: .semibold))
                .padding(.horizontal, 4)
                .padding(.vertical, 3)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.primary.opacity(0.18), lineWidth: 0.5))
                .buttonStyle(.plain)
                .help("Pin this variation to the bottom Pins strip without changing the canvas.")

                Button("B") {
                    FileMenu.afterEditing {
                        state.fillMixerB(named: "\(state.studio.variationsScope.name) Variant \(number)", from: preview,
                                         actionName: "Put Variation in B")
                        state.workspace.showsMixer = true
                    }
                }
                .font(.system(size: 9, weight: .semibold))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.primary.opacity(0.18), lineWidth: 0.5))
                .buttonStyle(.plain)
                .help("Send this variation to Mixer B without changing A.")
                .accessibilityLabel("Put variation \(number) in Mixer B")
            }
            .padding(3)
            .opacity(isHovering ? 1 : 0)
            .allowsHitTesting(isHovering)
            .animation(.easeOut(duration: 0.14), value: isHovering)
        }
        .onHover { isHovering = $0 }
        .contextMenu {
            Button("Apply Variation") {
                FileMenu.afterEditing {
                    state.applyVariation(variant, scope: state.studio.variationsScope, baseCamera: baseCamera)
                    state.studio.rerollVariations()
                }
            }
            Button("Pin Snapshot") {
                state.pinSnapshot(preview)
            }
            Button("Put in Mixer B") {
                FileMenu.afterEditing {
                    state.fillMixerB(named: "\(state.studio.variationsScope.name) Variant \(number)", from: preview,
                                     actionName: "Put Variation in B")
                    state.workspace.showsMixer = true
                }
            }
        }
        .help("Click to apply this \(state.studio.variationsScope.name.lowercased()) variation (one undo step) and explore around it.")
        .accessibilityLabel("\(state.studio.variationsScope.name) variation \(number)")
    }
}
