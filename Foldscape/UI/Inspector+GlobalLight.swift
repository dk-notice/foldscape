import SwiftUI

/// The Light tab's Global section (step 71-1; Sky rows before): what holds for all the light
/// in the scene at once, whichever light it came from.
extension Inspector {
    var globalLightSection: some View {
        InspectorSection(title: "Global", isExpanded: $showsGlobalLight, reset: {
            state.change(\.lighting, actionName: "Reset Global Light") { $0 = $0.withDefaults(.global) }
        }, status: InspectorStatus.globalLight(state.scene.lighting),
                         marks: ["bounces", "emissiveIsOn", "emissiveMultiplier"]) {
            // The multiplier carries the switch's mark too, as Sky Light's Brightness does.
            ScrubFieldRow(marks: ["bounces", "emissiveIsOn", "emissiveMultiplier"]) {
                wholeNumberField("Bounces", \.lighting.bounces, range: Lighting.bounceRange,
                                 help: "How many surfaces light may touch on its way to the camera: 1 is direct light only, each step up adds one more bounce between surfaces. More: deep crevices and insides fill with light, but the picture takes longer to clear.")
                    .marked("bounces")
                scrubField("Emissive multiplier", \.lighting.emissiveMultiplier,
                           range: Lighting.emissiveMultiplierRange, bar: .emissiveMultiplier,
                           actionName: "Change Emissive Multiplier", resetName: "Reset Emissive Multiplier",
                           help: "Master scale for all glowing surfaces (color stops, Emission driver, and Cut Face). 1 is as set; 0 mutes all surface emission. Shows nowhere while Emissive is switched off in the list of lights.")
                    .marked("emissiveMultiplier", "emissiveIsOn")
            }
            stopsRow(.emissive, name: "Emissive", mark: "emissiveMultiplier")
        }
    }
}
