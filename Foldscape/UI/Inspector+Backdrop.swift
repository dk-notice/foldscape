import SwiftUI

/// The Backdrop section (step 71-1; Sky rows before), first on the World tab since step 71-2:
/// what the camera sees behind the shape, when that isn't the sky that lights it. Off, the
/// backdrop is the sky, which is edited on Light: the link goes there.
extension Inspector {
    var backdropSection: some View {
        let lighting = state.scene.lighting
        return InspectorSection(
            title: "Backdrop",
            isExpanded: $showsBackdrop,
            reset: {
                state.change(\.lighting, actionName: "Reset Backdrop") { $0 = $0.withDefaults(.backdrop) }
            },
            status: InspectorStatus.backdrop(lighting),
            enable: SectionSwitch(
                isOn: lighting.separateBackground,
                help: "Use a separate backdrop color and brightness behind the shape while keeping the sky's light on the surface and reflections.",
                mark: "separateBackground",
                set: { state.set(\.lighting.separateBackground, to: $0,
                                 actionName: $0 ? "Use Separate Backdrop" : "Use Sky as Backdrop") }
            ),
            marks: ["separateBackground", "backgroundBrightness", "backgroundHorizon", "backgroundZenith",
                    "backgroundRadial", "backgroundRadialSize"]
        ) {
            // A blend passes through a backdrop part fade, part pool: past half it reads as the pool.
            let isRadial = lighting.backgroundRadial >= 0.5
            if lighting.separateBackground || state.filtersInspector {
                row("Shape", help: "Vertical: the backdrop fades from the Horizon color below to the Zenith color above. Radial: a soft pool of the Center color behind the shape, falling off to the Edge color, like a light on a studio's seamless paper.") {
                    // "Backdrop Shape" to the control channel: Ground's picker on this tab is
                    // "Shape" too, and a bare `choose Shape = Disc` must go on naming one control.
                    ControlPicker("Backdrop Shape", selection: Binding(
                        get: { isRadial },
                        set: { radial in
                            FileMenu.afterEditing {
                                state.set(\.lighting.backgroundRadial, to: radial ? 1 : 0,
                                          actionName: radial ? "Use Radial Backdrop" : "Use Vertical Backdrop")
                            }
                        }
                    ), ["Vertical": false, "Radial": true])
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.small)
                }
                .marked("backgroundRadial")
                ScrubFieldRow(marks: ["backgroundBrightness", "backgroundHorizon", "backgroundZenith"]) {
                    scrubField("Brightness", \.lighting.backgroundBrightness, range: Lighting.skyBrightnessRange,
                               bar: .skyBrightness, owner: "Backdrop",
                               help: "How bright the visible backdrop behind the shape is. 0 is pure black; does not change how the sky lights the shape.")
                        .marked("backgroundBrightness")
                    // One pair of colors for both shapes: the pool's edge is what the fade
                    // has below, its center what the fade has above.
                    colourTile(isRadial ? "Edge" : "Horizon", title: isRadial ? "Backdrop Edge" : "Backdrop Horizon",
                               \.lighting.backgroundHorizon, range: Lighting.colourRange,
                               help: (isRadial ? "Edge: the backdrop's color away from the pool. "
                                               : "Horizon: the visible backdrop's color low down. ") + Self.backdropHelp)
                        .marked("backgroundHorizon")
                    colourTile(isRadial ? "Center" : "Zenith", title: isRadial ? "Backdrop Center" : "Backdrop Zenith",
                               \.lighting.backgroundZenith, range: Lighting.colourRange,
                               help: (isRadial ? "Center: the color in the middle of the pool, behind the shape. "
                                               : "Zenith: the visible backdrop's color overhead. ") + Self.backdropHelp)
                        .marked("backgroundZenith")
                }
                if isRadial || state.filtersInspector {
                    ScrubFieldRow(marks: ["backgroundRadialSize"]) {
                        scrubField("Pool size", \.lighting.backgroundRadialSize,
                                   range: Lighting.backgroundRadialSizeRange, bar: .backdropPoolSize,
                                   owner: "Backdrop",
                                   help: "How wide the pool of light is: how far from its middle it is half way to the Edge color, as a share of the picture's height. It keeps that size in the frame when you zoom or change the lens, and stays behind the shape.")
                            .marked("backgroundRadialSize")
                    }
                }
            } else {
                tileNote("The backdrop is the sky. Turn on above to give it a brightness and colors of its own.")
            }
            if !state.filtersInspector {
                HStack(spacing: 8) {
                    if lighting.separateBackground {
                        ControlButton("Match Sky", action: { FileMenu.afterEditing { state.matchBackdropToSky() } }) {
                            Text("Match Sky")
                        }
                        .controlSize(.small)
                        .help("Copies the sky's brightness and colors into the backdrop, to darken or tint from there, and makes a Radial backdrop Vertical, as the sky is. The backdrop stays separate: later changes to the sky don't move it.")
                    }
                    Spacer(minLength: 4)
                    skyLightLink
                }
                // With the backdrop off too: a mood that has just switched it off says to
                // look here, and this is what it means.
                checkbox("Keep when applying a Mood", isOn: state.workspace.keepsBackdropWithMood,
                         help: "On: a Light → Mood changes the lights and the sky and leaves a separate backdrop as it is. Off: a mood switches a separate backdrop off, so the backdrop is the mood's sky. Remembered by the app, not saved in the scene.") {
                    state.workspace.keepsBackdropWithMood = $0
                }
                // Outside a labelled row a checkbox would take the inspector's row style
                // itself, its title in the label column (as Light's Follows camera says).
                .toggleStyle(.checkbox)
                .labeledContentStyle(.automatic)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// The sky has one editor, on Light: the backdrop's section points at it instead of
    /// repeating its rows.
    private var skyLightLink: some View {
        ControlButton("Edit Sky Light", action: {
            FileMenu.afterEditing {
                showsSky = true
                state.workspace.inspectorTab = .light
            }
        }) {
            Text("Edit Sky Light →")
        }
        .buttonStyle(.link)
        .controlSize(.small)
        .help("Opens Light → Sky Light, where the sky's brightness and colors are set. Changes nothing in the scene.")
    }

    private static let backdropHelp = "Only camera rays and fog see it; the sky above still lights the shape."
}
