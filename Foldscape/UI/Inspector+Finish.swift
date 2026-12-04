import SwiftUI

/// The Surface tab's Finish section (step 34a split it from the colors): how the surface
/// reflects. The Material menu (`MaterialPreset`), Roughness and Metal for the whole surface or
/// per color (each color's own is in its swatch, `Inspector+Colour.swift`), Glitter smoothing
/// and the clear coat. Every change goes through `AppState.set`, so it can be undone.
extension Inspector {
    var finishSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Finish", isExpanded: $showsFinish, reset: {
            state.set(\.material, to: state.scene.material.withDefaultFinish(), actionName: "Reset Finish")
        }) {
            LabeledContent("Material") { materialPresetMenu }
            toggleRow("Roughness and Metal per color", isOn: material.finishPerColour,
                      help: "Each color gets its own Roughness and Metal, set in its swatch: gold veins in matte stone. The coat stays one for the whole surface.") { on in
                state.set(\.material, to: state.scene.material.withFinishPerColour(on),
                          actionName: on ? "Roughness and Metal per Color" : "One Roughness and Metal")
            }
            let perColourHelp = material.finishPerColour ? " With Roughness and Metal per color on, this is only the banding's (Planes, Fold color below 1)." : ""
            numberRow("Roughness", \.material.roughness, range: Material.amountRange, bar: .roughness)
                .help("1 is matte, like chalk. Lower gives a shine, sharper towards 0 (polished).\(perColourHelp)")
                .disabled(!material.surfaceFinishShows)
            numberRow("Metal", \.material.metal, range: Material.amountRange, bar: .metal)
                .help("0 is stone, plastic or paint: a colorless shine over the color. 1 is metal: the reflection takes the surface color.\(perColourHelp)")
                .disabled(!material.surfaceFinishShows)
            numberRow("Glitter smoothing", \.material.glitterSmoothing, range: Material.amountRange, bar: .glitterSmoothing)
                .help("Calms the sparkle of a shiny surface whose detail is finer than a pixel, so the picture settles in fewer samples. Higher is calmer, and a little darker and softer. Does nothing when no color in use shines and there is no coat.")
                .disabled(!material.hasShine(planeCount: state.scene.fractal.planes.count))
            numberRow("Coat", \.material.coat, range: Material.amountRange, bar: .coat)
                .help("A clear glossy layer over the surface, like lacquer or glaze. 0 is none.")
            numberRow("Coat roughness", \.material.coatRoughness, range: Material.amountRange, bar: .coatRoughness)
                .help("How sharp the coat's reflections are: 0 is polished. The surface under it keeps its own Roughness.")
                .disabled(material.coat <= 0)
        }
    }

    /// The named materials (`MaterialPreset`): finishes, which keep the colors, then metals,
    /// which also set one plain color. Each is one undo step.
    private var materialPresetMenu: some View {
        Menu("Choose") {
            ForEach(MaterialPreset.finishes, id: \.name) { materialPresetButton($0) }
            Divider()
            ForEach(MaterialPreset.metals, id: \.name) { materialPresetButton($0) }
        }
        .fixedSize()
        .controlSize(.small)
        .help("Sets how the surface reflects (Roughness, Metal, Coat, Coat roughness). The metals below the line also replace the coloring with their own color.")
    }

    private func materialPresetButton(_ preset: MaterialPreset) -> some View {
        Button(preset.name) {
            FileMenu.afterEditing {
                state.set(\.material, to: state.scene.material.applying(preset), actionName: "\(preset.name) Material")
            }
        }
    }
}
