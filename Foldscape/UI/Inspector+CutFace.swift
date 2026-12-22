import SwiftUI

/// True Geode Cutout (Cut Face material override, step 64b): gives the exposed cross-section of
/// Shape → Cutout its own color (or keeps the fractal's interior bands for banded agates),
/// Roughness, Metal, Coat, and Emission.
extension Inspector {
    var cutFaceSection: some View {
        let cutFace = state.scene.material.cutFace
        return InspectorSection(
            title: "Cut Face",
            isExpanded: $showsCutFace,
            reset: {
                state.set(\.material, to: state.scene.material.withDefaultCutFace(), actionName: "Reset Cut Face")
            },
            status: InspectorStatus.cutFace(cutFace),
            enable: SectionSwitch(
                isOn: cutFace.isEnabled,
                help: "Overrides the surface color, shine, coat, and glow wherever Shape → Cutout slices through the fractal.",
                mark: "material.cutFace.isEnabled"
            ) { on in
                var updated = state.scene.material.cutFace
                updated.isEnabled = on
                updated.amount = 1
                state.set(\.material.cutFace, to: updated,
                          actionName: on ? "Enable Cut Face" : "Disable Cut Face")
            },
            marks: ["material.cutFace"]
        ) {
            if cutFace.isEnabled || state.filtersInspector {
                if state.scene.fractal.cutout.kind == .off {
                    note("Turn on Shape → Cutout (Slice or Sphere) to see the cut face.")
                }
                row("Color", help: "Color of the exposed cut cross-section when Color mix is above 0.") {
                    colourSwatch("Cut Face Color", \.material.cutFace.colour, range: Material.colourRange,
                                 help: "Color of the exposed cut cross-section when Color mix is above 0.")
                }
                .marked("material.cutFace.colour")
                numberRow("Color mix", \.material.cutFace.colourAmount, range: Material.amountRange,
                          bar: .cutFaceColourAmount, actionName: "Change Cut Face Color Mix",
                          help: "0 keeps the fractal's own interior bands (banded agate) while using the Cut Face finish; 1 paints a solid geode core in the Cut Face color.")
                    .marked("material.cutFace.colourAmount")
                numberRow("Roughness", \.material.cutFace.roughness, range: Material.amountRange, bar: .roughness,
                          actionName: "Change Cut Face Roughness",
                          help: "Surface Roughness on the cut face: 0 is mirror-polished crystal or agate, 1 is matte chalk.")
                    .marked("material.cutFace.roughness")
                numberRow("Metal", \.material.cutFace.metal, range: Material.amountRange, bar: .metal,
                          actionName: "Change Cut Face Metal",
                          help: "Metallic shine on the cut face: 0 is stone or crystal, 1 is solid metal.")
                    .marked("material.cutFace.metal")
                numberRow("Coat", \.material.cutFace.coat, range: Material.amountRange, bar: .coat,
                          actionName: "Change Cut Face Coat",
                          help: "Clear glossy glaze on the cut face alone, using Finish's Coat roughness. 0: none.")
                    .marked("material.cutFace.coat")
                numberRow("Emission", \.material.cutFace.emission, range: Material.emissionRange, bar: .emission,
                          actionName: "Change Cut Face Emission",
                          help: "Makes the cut face emit real path-traced light (glowing geode core or luminous agate bands). 0: off.")
                    .marked("material.cutFace.emission")
            } else {
                note("Turn on above to give Shape → Cutout's cross-section its own color, shine, or glow.")
            }
        }
    }
}
