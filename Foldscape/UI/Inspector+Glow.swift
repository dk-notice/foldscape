import SwiftUI

/// Glow (step 25b), in the Camera tab under Post: off by default. Strength and color never restart
/// the picture; Show glow and Size do (the renderer gathers the glow at that size). Every change is
/// one undo step.
extension Inspector {
    var glowSection: some View {
        let glow = state.scene.post.glow
        return InspectorSection(
            title: "Glow",
            isExpanded: $showsGlow,
            reset: resetGlow,
            status: InspectorStatus.glow(glow),
            enable: SectionSwitch(
                isOn: glow.isShown,
                help: "Edges, rims and the mouths of crevices light up where the view passes close to the shape. Striking against a dark sky.",
                mark: "post.glow.isShown"
            ) { shown in
                state.set(\.post.glow.isShown, to: shown, actionName: shown ? "Show Glow" : "Hide Glow")
            },
            marks: ["post.glow"]
        ) {
            if glow.isShown || state.filtersInspector {
                postRow("Strength", \.post.glow.strength, range: Glow.strengthRange, bar: .glowStrength,
                        help: "How bright the glow is. Strong glow with a dark sky gives a neon look.")
                    .marked("post.glow.strength")
                // A percentage of the shape's size (its bounding ball's radius).
                postRow("Size", \.post.glow.size, range: Glow.sizeRange, bar: .glowSize,
                        percent: true, unit: "%",
                        help: "How far out from the shape the glow reaches, as a share of the shape's size. Changing it starts the picture again.")
                    .marked("post.glow.size")
                let colourHelp = "The glow's color. Glow adds light, so it shows best against a dark sky."
                row("Color", help: colourHelp) {
                    colourSwatch("Glow Color", \.post.glow.colour, range: Glow.colourRange, help: colourHelp)
                }
                .marked("post.glow.colour")
            } else {
                note("Turn on above to add edge and crevice glow.")
            }
        }
    }

    /// Strength, size and color back to their defaults; whether it shows stays.
    private func resetGlow() {
        state.change(\.post.glow, actionName: "Reset Glow") {
            let isShown = $0.isShown
            $0 = Glow()
            $0.isShown = isShown
        }
    }
}
