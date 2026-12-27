import SwiftUI

/// True Geode Cutout (Cut Face material override, step 64b): gives the exposed cross-section of
/// Transform → Cutout its own color (or keeps the fractal's interior bands for banded agates),
/// Roughness, Metal, Coat, and Emission.
///
/// Laid out in step 70-2b (the Surface review, "Cut Face"): Transform makes the cut and this
/// section finishes the face it exposes, so with no cutout it is one row that leads there, and
/// with one it is three rows of tiles and a link back.
extension Inspector {
    var cutFaceSection: some View {
        let cutFace = state.scene.material.cutFace
        let cutout = state.scene.fractal.cutout.kind
        // With no cutout there is no face to switch on or reset: the saved finish waits. But
        // while the clip has keys or the Mixer holds a scene B, another key or scene may be
        // cut, and this one's Cut Face shapes the frames on the way there (`dimsInertControls`).
        let isCut = cutout != .off || !dimsInertControls
        return InspectorSection(
            title: "Cut Face",
            isExpanded: $showsCutFace,
            reset: isCut && cutFace.isEnabled ? {
                state.change(\.material, actionName: "Reset Cut Face") { $0 = $0.withDefaultCutFace() }
            } : nil,
            status: isCut ? InspectorStatus.cutFace(cutFace) : nil,
            enable: isCut || state.filtersInspector ? SectionSwitch(
                isOn: cutFace.isEnabled,
                help: "Overrides the surface color, shine, coat, and glow wherever Transform → Cutout slices through the fractal. Off: the cut stays and shows the fractal's own finish.",
                mark: "material.cutFace.isEnabled"
            ) { on in
                state.change(\.material.cutFace, actionName: on ? "Enable Cut Face" : "Disable Cut Face") {
                    $0.isEnabled = on
                    $0.amount = 1
                }
            } : nil,
            marks: ["material.cutFace"]
        ) {
            if !isCut {
                setUpCutoutLink
            } else if cutFace.isEnabled || state.filtersInspector {
                ScrubFieldRow(marks: ["material.cutFace.colour", "material.cutFace.colourAmount"]) {
                    controlTile("Color", help: Self.cutFaceColourHelp) {
                        colourSwatch("Cut Face Color", \.material.cutFace.colour, range: Material.colourRange,
                                     help: Self.cutFaceColourHelp)
                    }
                    // At Color mix 0 the face keeps the fractal's own bands and this does nothing.
                    .disabled(cutFace.colourAmount <= 0 && dimsInertControls)
                    .marked("material.cutFace.colour")
                    scrubField("Color mix", \.material.cutFace.colourAmount, range: Material.amountRange,
                               bar: .cutFaceColourAmount, actionName: "Change Cut Face Color Mix",
                               resetName: "Reset Cut Face Color Mix",
                               help: "0 keeps the fractal's own interior bands (banded agate) while using the Cut Face finish; 1 paints a solid geode core in the Cut Face color.")
                        .marked("material.cutFace.colourAmount")
                }
                // The same three, in the same order, as Finish's first row.
                ScrubFieldRow(marks: ["material.cutFace.roughness", "material.cutFace.metal", "material.cutFace.coat"]) {
                    scrubField("Roughness", \.material.cutFace.roughness, range: Material.amountRange, bar: .roughness,
                               actionName: "Change Cut Face Roughness", resetName: "Reset Cut Face Roughness",
                               help: "Surface Roughness on the cut face: 0 is mirror-polished crystal or agate, 1 is matte chalk.")
                        .marked("material.cutFace.roughness")
                    scrubField("Metal", \.material.cutFace.metal, range: Material.amountRange, bar: .metal,
                               actionName: "Change Cut Face Metal", resetName: "Reset Cut Face Metal",
                               help: "Metallic shine on the cut face: 0 is stone or crystal, 1 is solid metal.")
                        .marked("material.cutFace.metal")
                    scrubField("Coat", \.material.cutFace.coat, range: Material.amountRange, bar: .coat,
                               actionName: "Change Cut Face Coat", resetName: "Reset Cut Face Coat",
                               help: "Clear glossy glaze on the cut face alone, using Finish's Coat roughness. 0: none.")
                        .marked("material.cutFace.coat")
                }
                ScrubFieldRow(marks: ["material.cutFace.emission"]) {
                    scrubField("Emission", \.material.cutFace.emission, range: Material.emissionRange,
                               bar: .cutFaceEmission,
                               actionName: "Change Cut Face Emission", resetName: "Reset Cut Face Emission",
                               help: "Makes the cut face emit real path-traced light (glowing geode core or luminous agate bands). 0: off.")
                        .marked("material.cutFace.emission")
                }
                if !state.filtersInspector { editCutoutLink(cutout) }
            } else {
                tileNote("Turn on above to give the cut its own color, shine, or glow.")
                editCutoutLink(cutout)
            }
        }
    }

    /// Which cut the face belongs to, beside the way back to it.
    @ViewBuilder private func editCutoutLink(_ cutout: Cutout.Kind) -> some View {
        if cutout == .off {
            setUpCutoutLink
        } else {
            cutFaceLink("Edit Cutout in Transform", beside: cutout.name,
                        help: "Opens Transform → Cutout, where the cut is aimed and moved. Changes nothing in the scene.")
        }
    }

    private var setUpCutoutLink: some View {
        cutFaceLink("Set Up Cutout", beside: "Nothing is cut yet.",
                    help: "Opens Transform → Cutout, where Slice or Sphere cuts the fractal open. The Cut Face finish here is kept.")
    }

    /// A line of text with a link at its right end that opens Transform → Cutout.
    private func cutFaceLink(_ title: String, beside text: String, help: String) -> some View {
        HStack(spacing: 6) {
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            ControlButton(title, action: {
                FileMenu.afterEditing {
                    showsCutout = true
                    state.workspace.inspectorTab = .transform
                }
            }) {
                Text("\(title) →").lineLimit(1)
            }
            .buttonStyle(.link)
            .controlSize(.small)
            .help(help)
        }
    }

    private static let cutFaceColourHelp = "Color of the exposed cut cross-section when Color mix is above 0."
}
