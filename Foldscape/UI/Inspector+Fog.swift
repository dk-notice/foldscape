import SwiftUI

/// Distance fog (step 25a), in the Light tab between Sky and Ground: off by default. The fog takes
/// the sky's color in each direction, so it has no color of its own. Every change is one undo step.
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
                numberRow("Distance", \.lighting.fog.distance, range: Fog.distanceRange, bar: .fogDistance,
                          actionName: "Change Fog Distance",
                          help: "How far away things are half hidden. Smaller: thicker fog.")
                    .marked("fog.distance")
                numberRow("Hug ground", \.lighting.fog.hug, range: Fog.hugRange, bar: .fogHug,
                          actionName: "Change Fog Hug",
                          help: "0: even haze everywhere. Higher: mist that lies low at the ground's height and thins upward, even with the ground hidden.")
                    .marked("fog.hug")
                numberRow("Light shafts", \.lighting.fog.scatter, range: Fog.scatterRange, bar: .fogScatter,
                          actionName: "Change Light Shafts",
                          help: "Volumetric scattering from the sun and extra lights through the fog, casting 3D god rays and backlit haze planes. 0: off.")
                    .marked("fog.scatter")
                if fog.scatter > 0 || state.filtersInspector {
                    numberRow("Directionality", \.lighting.fog.anisotropy, range: Fog.anisotropyRange, bar: .fogAnisotropy,
                              actionName: "Change Shaft Directionality",
                              help: "Higher values concentrate bright forward-scattered sunbeams toward the camera; 0 is even isotropic mist; negative back-scatters.")
                        .marked("fog.anisotropy")
                }
            } else {
                note("Turn on above to add distance fog.")
            }
        }
    }

    /// Distance and hug back to their defaults; whether it shows stays.
    private func resetFog() {
        state.change(\.lighting, actionName: "Reset Fog") { $0 = $0.withDefaults(.fog) }
    }
}
