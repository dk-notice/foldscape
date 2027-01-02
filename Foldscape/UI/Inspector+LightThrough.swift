import SwiftUI

/// The Surface tab's Texture and Light Through sections (step 70-2a; Finish rows before it).
/// Texture is Micro-bump on one row. Light Through is the three ways light passes into the
/// solid, each an amount with its own controls shown beneath while it is above zero: Backlight
/// (the saved `translucency`), Glass (`transmission`) and Subsurface. The labels changed in
/// this step; the saved keys and animation tracks did not.
extension Inspector {
    // MARK: Texture

    var textureSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Texture", isExpanded: $showsTexture, reset: {
            state.change(\.material, actionName: "Reset Texture") { $0 = $0.withDefaultTexture() }
        }, status: InspectorStatus.texture(material),
                                marks: ["material.bump", "material.bumpSize", "material.bumpPattern"]) {
            // All three stay whatever the amount: the pattern and size chosen are kept at 0.
            ScrubFieldRow(marks: ["material.bumpPattern", "material.bump", "material.bumpSize"]) {
                menuTile("Pattern", title: material.bumpPattern.name, current: material.bumpPattern.name,
                         help: "Grain for stone and sandstone, Pores for coral and bone, Strata for carved layers, or Grooves following the fractal's orbit.",
                         // A Size still at its pattern's starting size follows the new pattern.
                         items: Material.BumpPattern.allCases.map { pattern in
                             .option(ControlOption(title: pattern.name) {
                                 FileMenu.afterEditing {
                                     state.change(\.material, actionName: "Change Bump Pattern") {
                                         $0 = $0.withBumpPattern(pattern)
                                     }
                                 }
                             })
                         })
                    .marked("material.bumpPattern")
                scrubField("Amount", \.material.bump, range: Material.bumpRange, bar: .bump,
                           actionName: "Change Micro-Bump", resetName: "Reset Micro-Bump",
                           help: "Procedural micro-surface texture that tilts the shading normal without changing geometry: stone grain, coral pores, carved strata, or orbit grooves. 0: off; above 1 exaggerates it.")
                    .marked("material.bump")
                scrubField("Size", \.material.bumpSize, range: Material.bumpSizeRange, bar: .bumpSize,
                           defaultValue: material.bumpPattern.startingSize,
                           actionName: "Change Bump Size", resetName: "Reset Bump Size",
                           help: "Size of the micro-surface features in fractal space. Smaller is finer grain; larger is broader carved texture.")
                    .marked("material.bumpSize")
            }
        }
    }

    // MARK: Light Through

    var lightThroughSection: some View {
        let material = state.scene.material
        // An effect's own tiles sit close under its amount (`groupRows`), apart from the next effect.
        return InspectorSection(title: "Light Through", isExpanded: $showsLightThrough, reset: {
            state.change(\.material, actionName: "Reset Light Through") { $0 = $0.withDefaultLightThrough() }
        }, status: InspectorStatus.lightThrough(material),
                                marks: ["material.translucency", "material.translucencyDepth", "material.translucencyColour",
                                        "material.transmission", "material.ior", "material.absorptionDepth",
                                        "material.subsurface", "material.subsurfaceDepth", "material.subsurfaceAnisotropy",
                                        "material.subsurfaceColour"]) {
            groupRows(marks: ["material.translucency", "material.translucencyDepth", "material.translucencyColour"]) {
                ScrubFieldRow(marks: ["material.translucency"]) {
                    scrubField("Backlight", \.material.translucency, range: Material.amountRange, bar: .translucency,
                               help: "Thin-edge backlighting through narrow coral fins, jade ridges, and wax edges when lit from behind. 0: off.")
                        .marked("material.translucency")
                }
                if material.translucency > 0 || state.filtersInspector {
                    // Two effects have a Depth and a Color, so each effect's tiles carry its name
                    // for the control channel.
                    ScrubFieldRow(marks: ["material.translucencyDepth", "material.translucencyColour"]) {
                        scrubField("Depth", \.material.translucencyDepth, range: Material.translucencyDepthRange,
                                   bar: .translucencyDepth, owner: "Backlight",
                                   help: "How thick an edge can be and still transmit backlight. Larger values let thicker walls glow.")
                            .marked("material.translucencyDepth")
                        colourTile("Color", title: "Backlight Color", \.material.translucencyColour, range: Material.colourRange,
                                   help: "Subsurface color glowing through thin backlit edges.")
                        .marked("material.translucencyColour")
                    }
                    .environment(\.controlSection, "Light Through/Backlight")
                }
            }
            groupRows(marks: ["material.transmission", "material.ior", "material.absorptionDepth"]) {
                ScrubFieldRow(marks: ["material.transmission"]) {
                    scrubField("Glass", \.material.transmission, range: Material.amountRange, bar: .transmission,
                               help: "Refractive glass or crystal transmission through the solid. 0: opaque; 1: clear or frosted glass depending on Roughness. \(Self.fullMetalHelp)")
                        .marked("material.transmission")
                }
                if material.transmission > 0 || state.filtersInspector {
                    ScrubFieldRow(marks: ["material.ior", "material.absorptionDepth"]) {
                        scrubField("IOR", \.material.ior, range: Material.iorRange, bar: .ior,
                                   help: "Index of refraction controlling Snell bending and Fresnel reflections: 1.33 for water, 1.5 for glass, 1.77 for sapphire, 2.42 for diamond.")
                            .marked("material.ior")
                        scrubField("Absorption depth", \.material.absorptionDepth, range: Material.absorptionDepthRange,
                                   bar: .absorptionDepth, actionName: "Change Glass Absorption Depth",
                                   resetName: "Reset Glass Absorption Depth",
                                   help: "Thickness in fractal units at which Beer–Lambert absorption reaches the surface color. Smaller deepens crystal tint; larger keeps glass clear.")
                            .marked("material.absorptionDepth")
                    }
                    .environment(\.controlSection, "Light Through/Glass")
                }
            }
            groupRows(marks: ["material.subsurface", "material.subsurfaceDepth", "material.subsurfaceAnisotropy",
                              "material.subsurfaceColour"]) {
                ScrubFieldRow(marks: ["material.subsurface"]) {
                    scrubField("Subsurface", \.material.subsurface, range: Material.amountRange, bar: .subsurface,
                               help: "Multi-bounce volumetric subsurface scattering inside the solid for wax, marble, jade, or milky crystal. 0: off. \(Self.fullMetalHelp)")
                        .marked("material.subsurface")
                }
                if material.subsurface > 0 || state.filtersInspector {
                    ScrubFieldRow(marks: ["material.subsurfaceDepth", "material.subsurfaceAnisotropy", "material.subsurfaceColour"]) {
                        scrubField("Depth", \.material.subsurfaceDepth, range: Material.subsurfaceDepthRange,
                                   bar: .subsurfaceDepth, owner: "Subsurface",
                                   help: "Mean free path in fractal units that light travels between scatters inside the volume. Larger values glow deeper through thick ridges.")
                            .marked("material.subsurfaceDepth")
                        scrubField("Directionality", \.material.subsurfaceAnisotropy, range: Material.subsurfaceAnisotropyRange,
                                   bar: .subsurfaceAnisotropy, owner: "Subsurface",
                                   help: "How straight light keeps going inside the solid. Higher values make thin edges glow when lit from behind, while thick parts look as before. 0: scattered evenly.")
                            .marked("material.subsurfaceAnisotropy")
                        colourTile("Color", title: "Subsurface Color", \.material.subsurfaceColour, range: Material.colourRange,
                                   help: "Color of light scattered inside the volume during multi-bounce subsurface scattering.")
                        .marked("material.subsurfaceColour")
                    }
                    .environment(\.controlSection, "Light Through/Subsurface")
                }
            }
        }
    }

    /// Metal scales both down to nothing (the Surface review's trial, UI-031). The tiles stay
    /// live there, since a Metal driver can leave part of the surface less than full metal.
    private static let fullMetalHelp = "No effect where the surface is full metal (Metal 1)."
}
