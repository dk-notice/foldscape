import SwiftUI

/// Distance fog (step 25a), on the World tab between Backdrop and Ground: off by default. The
/// fog takes the visible background's color in each direction, so it has no color of its own.
/// Two rows of number tiles (step 71-2). Every change is one undo step.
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
                ScrubFieldRow(marks: ["fog.distance", "fog.hug"]) {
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
                               help: "How far away things are half hidden. Smaller: thicker fog.")
                        .marked("fog.distance")
                    scrubField("Hug ground", \.lighting.fog.hug, range: Fog.hugRange, bar: .fogHug,
                               actionName: "Change Fog Hug", resetName: "Reset Fog Hug",
                               help: "0: even haze everywhere. Higher: mist that lies low at the ground's height and thins upward, even with the ground hidden.")
                        .marked("fog.hug")
                }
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
            } else {
                tileNote("Turn on above to add distance fog.")
            }
        }
    }

    /// Shares of the value (step 71-3): one percent a point halves or doubles the distance in
    /// seventy points, and an arrow key moves it five percent. Option makes each a tenth.
    static let fogDistancePerPoint = 0.01, fogDistanceNudge = 0.05

    /// Distance and hug back to their defaults; whether it shows stays.
    private func resetFog() {
        state.change(\.lighting, actionName: "Reset Fog") { $0 = $0.withDefaults(.fog) }
    }
}
