import SwiftUI

/// 3×3 visual exploration grid: shows the current scene in the center surrounded by 8 mutations
/// (Shape, Surface, or Light at Gentle / Medium / Wild strength). Clicking any surrounding tile
/// applies it as one undo step and rolls 8 fresh neighbors around the new center so you can steer
/// visually without touching raw parameters.
struct VariationsSheet: View {
    @Bindable var state: AppState
    @Environment(\.dismiss) private var dismiss

    private let tileSize = SIMD2<Int>(160, 120)
    private let columns = [
        GridItem(.flexible(minimum: 150), spacing: 10),
        GridItem(.flexible(minimum: 150), spacing: 10),
        GridItem(.flexible(minimum: 150), spacing: 10),
    ]

    /// Camera-safe shape variations resolved asynchronously through the GPU probe so no tile starts
    /// inside the mutated fractal. Surface and Light don't move geometry and compute synchronously.
    @State private var resolvedShapeVariants: [SceneModel]?
    @State private var resolvedShapeKey: ShapeVariationsKey?

    private struct ShapeVariationsKey: Equatable {
        var scene: SceneModel
        var strength: Mutation.Strength
        var seed: UInt64
        var isReady: Bool
    }

    var body: some View {
        // Read `mixer` so the footer Undo button refreshes after sending a variant to Mixer B.
        let _ = state.mixer
        let base = state.scene
        let scope = state.variationsScope
        let strength = state.mutationStrength
        let seed = state.variationsSeed
        let shapeKey: ShapeVariationsKey? = scope == .shape
            ? ShapeVariationsKey(scene: base, strength: strength, seed: seed, isReady: state.isThumbnailRendererReady)
            : nil
        let variants: [SceneModel]? = {
            if scope != .shape || state.resolveShapeVariations == nil {
                return Mutation.variations(of: base, scope: scope, strength: strength, baseSeed: seed, count: 8)
            }
            return resolvedShapeKey == shapeKey ? resolvedShapeVariants : nil
        }()
        VStack(spacing: 12) {
            header
            Divider()
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(0..<9, id: \.self) { slot in
                    if slot == 4 {
                        centerTile(base)
                    } else {
                        let variantIndex = slot < 4 ? slot : slot - 1
                        if let variants, variantIndex < variants.count {
                            variantTile(variants[variantIndex], number: variantIndex + 1)
                        } else {
                            resolvingTile
                        }
                    }
                }
            }
            Divider()
            footer
        }
        .padding(16)
        .frame(minWidth: 560, minHeight: 520)
        .task(id: shapeKey) {
            guard let shapeKey, resolvedShapeKey != shapeKey, let resolve = state.resolveShapeVariations else { return }
            let resolved = await resolve(shapeKey.scene, shapeKey.strength, shapeKey.seed, 8)
            guard !Task.isCancelled, let resolved else { return }
            resolvedShapeVariants = resolved
            resolvedShapeKey = shapeKey
        }
    }

    private var resolvingTile: some View {
        ZStack {
            Rectangle().fill(.black.opacity(0.28))
            ProgressView()
                .controlSize(.mini)
                .opacity(0.5)
        }
        .aspectRatio(CGFloat(tileSize.x) / CGFloat(max(tileSize.y, 1)), contentMode: .fit)
        .clipShape(.rect(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.primary.opacity(0.14), lineWidth: 1)
        )
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("Variations")
                .font(.headline)
            Picker("Scope", selection: $state.variationsScope) {
                ForEach(Mutation.Scope.allCases, id: \.self) { scope in
                    Text(scope.name).tag(scope)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 190)
            .help("Which part of the scene to vary. Camera framing and untouched parts stay fixed.")

            Picker("Strength", selection: $state.mutationStrength) {
                ForEach(Mutation.Strength.allCases, id: \.self) { strength in
                    Text(strength.name).tag(strength)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 190)
            .help("How far each variation moves from the center scene.")

            Spacer()

            Button("Roll Again", systemImage: "dice") {
                state.rerollVariations()
            }
            .help("Generate 8 new variations around the current center scene.")
        }
        .controlSize(.small)
    }

    private func centerTile(_ scene: SceneModel) -> some View {
        SceneThumbnail(state: state, scene: scene, size: tileSize)
            .clipShape(.rect(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(.tint, lineWidth: 2.5)
            )
            .overlay(alignment: .bottomLeading) {
                Text("Current")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.ultraThinMaterial, in: .capsule)
                    .padding(6)
            }
            .help("Your current scene. Click any surrounding tile to steer toward it.")
    }

    private func variantTile(_ variant: SceneModel, number: Int) -> some View {
        Button {
            FileMenu.afterEditing {
                state.applyVariation(variant, scope: state.variationsScope)
                state.rerollVariations()
            }
        } label: {
            SceneThumbnail(state: state, scene: variant, size: tileSize)
                .clipShape(.rect(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(.primary.opacity(0.14), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 4) {
                Button("Pin", systemImage: "pin") {
                    state.pinSnapshot(variant)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .help("Pin this variation to the Snapshot strip without leaving the grid.")
                Button("B") {
                    FileMenu.afterEditing {
                        state.fillMixerB(named: "\(state.variationsScope.name) Variant \(number)", from: variant,
                                         actionName: "Put Variation in B")
                        state.showsMixer = true
                    }
                }
                .font(.caption2.weight(.semibold))
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .help("Send this variation to Mixer B without changing A.")
                .accessibilityLabel("Put variation \(number) in Mixer B")
            }
            .padding(5)
        }
        .contextMenu {
            Button("Apply Variation") {
                FileMenu.afterEditing {
                    state.applyVariation(variant, scope: state.variationsScope)
                    state.rerollVariations()
                }
            }
            Button("Pin Snapshot") {
                state.pinSnapshot(variant)
            }
            Button("Put in Mixer B") {
                FileMenu.afterEditing {
                    state.fillMixerB(named: "\(state.variationsScope.name) Variant \(number)", from: variant,
                                     actionName: "Put Variation in B")
                    state.showsMixer = true
                }
            }
        }
        .help("Click to apply this \(state.variationsScope.name.lowercased()) variation (one undo step) and explore around it.")
        .accessibilityLabel("\(state.variationsScope.name) variation \(number)")
    }

    private var footer: some View {
        HStack {
            Text("Click any neighbor to adopt it and explore around it. Undo (⌘Z) steps back.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Undo") {
                state.undoManager?.undo()
            }
            .disabled(!(state.undoManager?.canUndo ?? false))
            .controlSize(.small)
            Button("Done") { dismiss() }
                .keyboardShortcut(.cancelAction)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
    }
}
