import SwiftUI

/// Glow (step 25b), in the Camera tab under Post: off by default. Strength and color never restart
/// the picture; Show glow and Size do (the renderer gathers the glow at that size). Every change is
/// one undo step.
extension Inspector {
    var glowSection: some View {
        InspectorSection(title: "Glow", isExpanded: $showsGlow, reset: resetGlow, marks: ["post.glow"]) {
            toggleRow("Show glow", isOn: state.scene.post.glow.isShown,
                      help: "Edges, rims and the mouths of crevices light up where the view passes close to the shape. Striking against a dark sky.") { shown in
                state.set(\.post.glow.isShown, to: shown, actionName: shown ? "Show Glow" : "Hide Glow")
            }
            .marked("post.glow.isShown")
            if state.scene.post.glow.isShown {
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
            }
        }
    }

    /// Strength, size and color back to their defaults; whether it shows stays.
    private func resetGlow() {
        var glow = Glow()
        glow.isShown = state.scene.post.glow.isShown
        state.set(\.post.glow, to: glow, actionName: "Reset Glow")
    }
}
