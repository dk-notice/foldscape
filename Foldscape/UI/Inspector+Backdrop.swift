import SwiftUI

/// The Backdrop section (step 71-1; Sky rows before): what the camera sees behind the shape,
/// when that isn't the sky that lights it. Off, the backdrop is the sky. On the Light tab
/// until World's step moves it there.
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
                                 actionName: $0 ? "Use Separate Backdrop" : "Match Backdrop to Sky") }
            ),
            marks: ["separateBackground", "backgroundBrightness", "backgroundHorizon", "backgroundZenith"]
        ) {
            if lighting.separateBackground || state.filtersInspector {
                ScrubFieldRow(marks: ["backgroundBrightness", "backgroundHorizon", "backgroundZenith"]) {
                    scrubField("Brightness", \.lighting.backgroundBrightness, range: Lighting.skyBrightnessRange,
                               bar: .skyBrightness, owner: "Backdrop",
                               help: "How bright the visible backdrop behind the shape is. 0 is pure black; does not change how the sky lights the shape.")
                        .marked("backgroundBrightness")
                    colourTile("Horizon", title: "Backdrop Horizon", \.lighting.backgroundHorizon,
                               range: Lighting.colourRange,
                               help: "Horizon: the visible backdrop's color low down. " + Self.backdropHelp)
                        .marked("backgroundHorizon")
                    colourTile("Zenith", title: "Backdrop Zenith", \.lighting.backgroundZenith,
                               range: Lighting.colourRange,
                               help: "Zenith: the visible backdrop's color overhead. " + Self.backdropHelp)
                        .marked("backgroundZenith")
                }
            } else {
                tileNote("The backdrop is the sky. Turn on above to give it a brightness and colors of its own.")
            }
        }
    }

    private static let backdropHelp = "The visible backdrop's colors near the horizon and overhead. Only camera rays and fog see it; the sky above still lights the shape."
}
