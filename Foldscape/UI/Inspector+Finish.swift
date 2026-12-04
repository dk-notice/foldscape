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
            row("Material", help: "Ready-made finishes, from chalk to car paint: they set Roughness, Metal and the coat below. The metals under the line also paint the shape one color.") {
                materialPresetMenu
            }
            toggleRow("Roughness and Metal per color", isOn: material.finishPerColour,
                      help: "Gives each color its own Roughness and Metal, set in its swatch: gold veins in matte stone, say. The coat stays one for the whole surface.") { on in
                state.set(\.material, to: state.scene.material.withFinishPerColour(on),
                          actionName: on ? "Roughness and Metal per Color" : "One Roughness and Metal")
            }
            // With a finish per color, these two set only the banding's, and are greyed out
            // when no banding shows.
            let perColourHelp = material.finishPerColour ? " With Roughness and Metal per color on, this sets only the banding's (Planes, Fold color below 1)." : ""
            numberRow("Roughness", \.material.roughness, range: Material.amountRange, bar: .roughness,
                      help: Self.roughnessHelp + perColourHelp)
                .disabled(!material.surfaceFinishShows)
            numberRow("Metal", \.material.metal, range: Material.amountRange, bar: .metal,
                      help: Self.metalHelp + perColourHelp)
                .disabled(!material.surfaceFinishShows)
            numberRow("Glitter smoothing", \.material.glitterSmoothing, range: Material.amountRange, bar: .glitterSmoothing,
                      help: "Calms the sparkle of a shiny shape with detail finer than a pixel, so the picture settles sooner. Higher: calmer, a little darker and softer. Greyed out while nothing shines.")
                .disabled(!material.hasShine(planeCount: state.scene.fractal.planes.count))
            numberRow("Coat", \.material.coat, range: Material.amountRange, bar: .coat,
                      help: "A clear glossy layer over the surface, like lacquer or glaze; the color under it looks deeper. 0: none.")
            numberRow("Coat roughness", \.material.coatRoughness, range: Material.amountRange, bar: .coatRoughness,
                      help: "How sharp the coat's reflections are: 0 is polished. The surface under it keeps its own Roughness. Greyed out while Coat is 0.")
                .disabled(material.coat <= 0)
        }
    }

    /// The fractal's Roughness and Metal, on the Finish rows and in a color's swatch alike.
    static let roughnessHelp = "1: matte, like chalk. Lower: shinier, with highlights and reflections; 0 is polished like a mirror."
    static let metalHelp = "0: stone, plastic or paint, with a colorless shine. 1: metal, whose reflections take the surface's color."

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
    }

    private func materialPresetButton(_ preset: MaterialPreset) -> some View {
        Button(preset.name) {
            FileMenu.afterEditing {
                state.set(\.material, to: state.scene.material.applying(preset), actionName: "\(preset.name) Material")
            }
        }
    }
}
