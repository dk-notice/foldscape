import SwiftUI

/// The Light tab's Sky Light section (step 71-1 split the Sky section in four: Mood, this,
/// Backdrop and Global): the light the sky gives, and the sun's halo in it (step 25a). Part of
/// the scene, so every change is undoable (through `AppState.set`).
extension Inspector {
    var skyLightSection: some View {
        let lighting = state.scene.lighting
        return InspectorSection(title: "Sky Light", isExpanded: $showsSky, reset: {
            state.change(\.lighting, actionName: "Reset Sky Light") { $0 = $0.withDefaults(.sky) }
        }, status: InspectorStatus.sky(lighting),
                                marks: ["skyIsOn", "skyBrightness", "skyHorizon", "skyZenith", "skyBelowAmount", "skyBelow",
                                        "haloStrength", "haloSize"]) {
            // Brightness carries the switch's mark too: the switch is in the Light Stack, under
            // another track's heading, and "only animated" would leave this section empty for a
            // clip that only switches the sky.
            ScrubFieldRow(marks: ["skyIsOn", "skyBrightness", "skyHorizon", "skyZenith"]) {
                scrubField("Brightness", \.lighting.skyBrightness, range: Lighting.skyBrightnessRange,
                           bar: .skyBrightness, owner: "Sky",
                           help: "How bright the sky is. The sky lights the scene too, filling in the shadows; 0 leaves only the lights, against black. Shows nowhere while Sky is switched off in the list of lights.")
                    .marked("skyBrightness", "skyIsOn")
                colourTile("Horizon", title: "Sky Horizon", \.lighting.skyHorizon, range: Lighting.colourRange,
                           help: "Horizon: the sky's color low down. " + Self.skyHelp)
                    .marked("skyHorizon")
                colourTile("Zenith", title: "Sky Zenith", \.lighting.skyZenith, range: Lighting.colourRange,
                           help: "Zenith: the sky's color overhead. " + Self.skyHelp)
                    .marked("skyZenith")
            }
            stopsRow(.sky, name: "Sky Brightness", mark: "skyBrightness")
            ScrubFieldRow(marks: ["skyBelowAmount", "skyBelow"]) {
                scrubField("Below amount", \.lighting.skyBelowAmount, range: Lighting.skyBelowAmountRange,
                           bar: .skyBelowAmount, owner: "Sky",
                           help: "How far the sky below the horizon is taken to the Below color, so less light comes from underneath and a floating shape's underside falls into shadow. 0: the sky as it was, the Horizon color all the way down. The sky above the horizon doesn't change.")
                    .marked("skyBelowAmount")
                // In place whatever the amount is, so its tile keeps its width (as Halo size).
                colourTile("Below", title: "Sky Below", \.lighting.skyBelow, range: Lighting.colourRange,
                           help: "Below: the sky's color under the horizon, by Below amount. Black gives no light from below; a dim tint is light bounced off a floor. Grayed out while Below amount is 0.")
                    .disabled(lighting.skyBelowAmount <= 0 && dimsInertControls)
                    .marked("skyBelow")
            }
            ScrubFieldRow(marks: ["haloStrength", "haloSize"]) {
                scrubField("Halo", \.lighting.haloStrength, range: Lighting.haloStrengthRange, bar: .halo,
                           help: "A glow around the sun, in the sky and in fog. 0: off.")
                    .marked("haloStrength")
                // In place whatever Halo is, so Halo's tile keeps its width while it is scrubbed up from 0.
                scrubField("Halo size", \.lighting.haloSize, range: Lighting.haloSizeRange, bar: .haloSize,
                           unit: "°", actionName: "Change Halo Size", resetName: "Reset Halo Size",
                           help: "How far the sun's glow spreads: the angle from the sun where it is half as bright. Grayed out while Halo is 0.")
                    .disabled(lighting.haloStrength <= 0 && dimsInertControls)
                    .marked("haloSize")
            }
        }
    }

    private static let skyHelp = "The sky's colors near the horizon and overhead. Its light takes these colors, so they tint the shadows too."
}
