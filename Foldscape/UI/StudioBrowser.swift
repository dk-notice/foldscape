import simd
import SwiftUI

/// Which visual shelf is open in `StudioBrowser`. Viewing choice: not saved in scene files.
enum StudioBrowserTab: String, CaseIterable {
    case presets
    case symmetries

    var name: String {
        switch self {
        case .presets: "Presets"
        case .symmetries: "Symmetries"
        }
    }
}

/// Left-hand visual browser for picking presets and Platonic symmetries by rendered thumbnail
/// instead of math names. Clicking a preset loads it (one undo step); the subtle "→ B" action
/// sends it straight to Mixer B. Clicking a symmetry replaces the current fractal's symmetry
/// while keeping colors, light, and camera intact (one undo step).
struct StudioBrowser: View {
    @Bindable var state: AppState

    private let columns = [
        GridItem(.flexible(minimum: 90), spacing: 8),
        GridItem(.flexible(minimum: 90), spacing: 8),
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch state.studioBrowserTab {
                    case .presets:
                        presetsContent
                    case .symmetries:
                        symmetriesContent
                    }
                }
                .padding(10)
            }
        }
        .frame(width: 248)
        .background(.bar)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Picker("Browse", selection: $state.studioBrowserTab) {
                ForEach(StudioBrowserTab.allCases, id: \.self) { tab in
                    Text(tab.name).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)

            Button {
                FileMenu.afterEditing { state.openVariations() }
            } label: {
                Image(systemName: "square.grid.3x3")
            }
            .buttonStyle(.borderless)
            .controlSize(.small)
            .help("Open the 3×3 Variations grid (⌥⌘V)")
            .accessibilityLabel("Variations")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    // MARK: Presets

    @ViewBuilder private var presetsContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Built-in")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Save Current…", systemImage: "plus") {
                    FileMenu.afterEditing {
                        PresetsMenu.saveAsPreset(state: state, scene: state.shownScene.clamped())
                    }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .controlSize(.small)
                .help("Save the current picture as a preset.")
            }
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(state.builtInPresets, id: \.name) { preset in
                    presetTile(preset)
                }
            }
        }

        if !state.userPresets.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Your Presets")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(state.userPresets, id: \.name) { preset in
                        presetTile(preset)
                    }
                }
            }
        }
    }

    private func presetTile(_ preset: Preset) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                FileMenu.afterEditing {
                    state.load(preset.scene, from: nil, actionName: "Choose Preset")
                }
            } label: {
                SceneThumbnail(state: state, scene: preset.scene)
                    .clipShape(.rect(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(.primary.opacity(0.12), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .overlay(alignment: .topTrailing) {
                Button("B") {
                    FileMenu.afterEditing {
                        state.fillMixerB(named: preset.name, from: preset.scene, actionName: "Put Preset in B")
                        state.showsMixer = true
                    }
                }
                .font(.caption2.weight(.semibold))
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .padding(4)
                .help("Put \(preset.name) into Mixer B.")
                .accessibilityLabel("Put \(preset.name) in Mixer B")
            }
            .contextMenu {
                Button("Load Preset") {
                    FileMenu.afterEditing {
                        state.load(preset.scene, from: nil, actionName: "Choose Preset")
                    }
                }
                Button("Put in Mixer B") {
                    FileMenu.afterEditing {
                        state.fillMixerB(named: preset.name, from: preset.scene, actionName: "Put Preset in B")
                        state.showsMixer = true
                    }
                }
            }
            Text(preset.name)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(.primary)
        }
        .help("Load \(preset.name). Click B to load it into Mixer B instead.")
    }

    // MARK: Symmetries

    /// Renders all 12 Platonic symmetry × center-place shapes using the current scene's colors,
    /// lighting, and camera, debounced so inspector slider drags never churn thumbnails.
    @ViewBuilder private var symmetriesContent: some View {
        let baseScene = state.scene
        let activeSymmetry = Symmetry.matching(baseScene.fractal)
        // Order: Icosahedral, Octahedral, Tetrahedral (most sculptural first).
        let families: [Symmetry] = [.icosahedral, .octahedral, .tetrahedral]
        ForEach(families, id: \.self) { symmetry in
            VStack(alignment: .leading, spacing: 6) {
                Text(symmetry.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(Symmetry.CentrePlace.allCases, id: \.self) { place in
                        symmetryTile(symmetry: symmetry, place: place, baseScene: baseScene,
                                     isActiveFamily: activeSymmetry == symmetry)
                    }
                }
            }
        }
    }

    private func symmetryTile(symmetry: Symmetry, place: Symmetry.CentrePlace, baseScene: SceneModel,
                              isActiveFamily: Bool) -> some View {
        var preview = baseScene
        preview.fractal = baseScene.fractal.withSymmetry(symmetry, centreAt: place)
        let isCurrent = isActiveFamily && simd_distance(
            simd_normalize(baseScene.fractal.centre),
            symmetry.centreDirection(place)
        ) < 1e-3
        let label = symmetry.shapeName(place)
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                FileMenu.afterEditing {
                    state.applySymmetry(symmetry, centreAt: place)
                }
            } label: {
                SceneThumbnail(state: state, scene: preview, debounce: .milliseconds(250))
                    .clipShape(.rect(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.12)),
                                          lineWidth: isCurrent ? 2 : 1)
                    )
            }
            .buttonStyle(.plain)
            Text(label)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(isCurrent ? .primary : .secondary)
        }
        .help("Apply \(symmetry.name) symmetry (\(place.name): \(label)), keeping your current colors, light, and camera.")
    }
}
