import SwiftUI

/// Distance fog (step 25a), on the World tab between Backdrop and Ground: off by default. The
/// fog takes the visible background's color in each direction unless Tint amount gives it one
/// of its own (step 87). Three rows of tiles (step 71-2). Every change is one undo step.
extension Inspector {
    var fogSection: some View {
        let fog = state.scene.lighting.fog
        return InspectorSection(
            title: "Fog",
            isExpanded: $showsFog,
            reset: resetFog,
            status: InspectorStatus.fog(fog),
            enable: SectionSwitch(
                isOn: fog.isShown,
                help: "Far things fade into the sky, and an endless ground melts into it at the horizon. Good for depth and mood.",
                mark: "fog.isShown",
                set: state.setFogShown
            ),
            marks: ["fog"]
        ) {
            if fog.isShown || state.filtersInspector {
                ScrubFieldRow(marks: ["fog.distance", "fog.start", "fog.hug"]) {
                    // How far is far depends on the scene's size, so the tile has no bar. It
                    // scrubs by a share of its value a point, not an amount: the same drag
                    // serves a close-up's 0.05 and a landscape's 500.
                    scrubField("Distance", \.lighting.fog.distance, range: Fog.distanceRange,
                               bar: SliderTravel(range: Fog.distanceRange, scale: .logarithmic), showsBar: false,
                               scrubPerPoint: Self.fogDistancePerPoint, nudgeAmount: Self.fogDistanceNudge,
                               // Three digits wherever the value is: at three decimals a
                               // percent of 0.02 would not show, and the scrub would look stuck.
                               format: .number.precision(.significantDigits(1...3)),
                               owner: "Fog",
                               help: "How far away things are half hidden. Smaller: thicker fog. With Scale with camera on, a multiple of the camera's distance to its target.")
                        .marked("fog.distance")
                    scrubField("Start", \.lighting.fog.start, range: Fog.startRange, bar: .fogStart,
                               actionName: "Change Fog Start", resetName: "Reset Fog Start",
                               help: "How far in front of the camera the fog begins, as a multiple of the camera's distance to its target. 0: at the lens. 1: at the target, so everything nearer stays clear and only what is behind it hazes. Light shafts begin there too.")
                        .marked("fog.start")
                    scrubField("Hug ground", \.lighting.fog.hug, range: Fog.hugRange, bar: .fogHug,
                               actionName: "Change Fog Hug", resetName: "Reset Fog Hug",
                               help: "0: even haze everywhere. Higher: mist that lies low at the ground's height and thins upward, even with the ground hidden. With Scale with camera on, it thins over camera distances.")
                        .marked("fog.hug")
                }
                checkbox("Scale with camera", isOn: fog.scalesWithCamera,
                         help: "Counts Distance and Hug ground in camera distances instead of world units, so the haze and its light shafts look the same as you zoom in: for close-ups. Off: the fog belongs to the world, and thins as the camera closes in. Switching rewrites the two numbers so the picture stays.") {
                    state.setFogScalesWithCamera($0)
                }
                // Outside a labelled row a checkbox would take the inspector's row style
                // itself, its title in the label column (as `foldSwitch` says).
                .toggleStyle(.checkbox)
                .labeledContentStyle(.automatic)
                .frame(maxWidth: .infinity, alignment: .leading)
                .marked("fog.scalesWithCamera")
                ScrubFieldRow(marks: ["fog.scatter", "fog.anisotropy"]) {
                    scrubField("Light shafts", \.lighting.fog.scatter, range: Fog.scatterRange, bar: .fogScatter,
                               actionName: "Change Light Shafts", resetName: "Reset Light Shafts",
                               help: "Volumetric scattering from the sun and extra lights through the fog, casting 3D god rays and backlit haze planes. 0: off.")
                        .marked("fog.scatter")
                    // In place whatever Light shafts is, so its tile keeps its width while it
                    // is scrubbed up from 0 (as Halo size beside Halo).
                    scrubField("Directionality", \.lighting.fog.anisotropy, range: Fog.anisotropyRange,
                               bar: .fogAnisotropy,
                               actionName: "Change Shaft Directionality", resetName: "Reset Shaft Directionality",
                               help: "Higher values concentrate bright forward-scattered sunbeams toward the camera; 0 is even isotropic mist; negative back-scatters. Grayed out while Light shafts is 0.")
                        .disabled(fog.scatter <= 0 && dimsInertControls)
                        .marked("fog.anisotropy")
                }
                ScrubFieldRow(marks: ["fog.tintAmount", "fog.tint", "fog.tintBrightness"]) {
                    scrubField("Tint amount", \.lighting.fog.tintAmount, range: Fog.tintAmountRange, bar: .fogTintAmount,
                               actionName: "Change Fog Tint Amount", resetName: "Reset Fog Tint Amount",
                               help: "How far the fog takes a color of its own instead of the background's. 0: the fog fades things into the sky or backdrop behind them. 1: the fog is the Tint color everywhere, so it shows against a black backdrop.")
                        .marked("fog.tintAmount")
                    // In place whatever the amount is, so the tiles keep their width (as Halo size).
                    colourTile("Tint", title: "Fog Tint", \.lighting.fog.tint, range: Lighting.colourRange,
                               help: "Tint: the fog's own color, by Tint amount. Light shafts keep the color of their lights. Grayed out while Tint amount is 0.")
                        .disabled(fog.tintAmount <= 0 && dimsInertControls)
                        .marked("fog.tint")
                    scrubField("Tint brightness", \.lighting.fog.tintBrightness, range: Fog.tintBrightnessRange,
                               bar: .fogTintBrightness,
                               actionName: "Change Fog Tint Brightness", resetName: "Reset Fog Tint Brightness",
                               help: "How bright the fog's own color is, as Brightness is for the sky's colors. Grayed out while Tint amount is 0.")
                        .disabled(fog.tintAmount <= 0 && dimsInertControls)
                        .marked("fog.tintBrightness")
                }
            } else {
                tileNote("Turn on above to add distance fog.")
            }
        }
    }

    /// Shares of the value (step 71-3): one percent a point halves or doubles the distance in
    /// seventy points, and an arrow key moves it five percent. Option makes each a tenth.
    static let fogDistancePerPoint = 0.01, fogDistanceNudge = 0.05

    /// Every fog setting back to its default; whether it shows stays.
    private func resetFog() {
        state.change(\.lighting, actionName: "Reset Fog") { $0 = $0.withDefaults(.fog) }
    }
}
