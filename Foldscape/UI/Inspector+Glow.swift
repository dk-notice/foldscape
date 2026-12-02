import SwiftUI

/// Glow (step 25b), in the Camera tab under Post: off by default. Strength and color never restart
/// the picture; Show glow and Size do (the renderer gathers the glow at that size). Every change is
/// one undo step.
extension Inspector {
    var glowSection: some View {
        InspectorSection(title: "Glow", isExpanded: $showsGlow, reset: resetGlow) {
            LabeledContent("") {
                Toggle("Show glow", isOn: Binding(
                    get: { state.scene.post.glow.isShown },
                    set: { shown in
                        FileMenu.afterEditing { state.set(\.post.glow.isShown, to: shown, actionName: shown ? "Show Glow" : "Hide Glow") }
                    }))
                    .help("Edges, rims and the mouths of crevices light up where the camera's view passes close to the shape")
            }
            if state.scene.post.glow.isShown {
                postRow("Strength", \.post.glow.strength, range: Glow.strengthRange, slider: 0...1)
                    .help("How bright the glow is")
                // A percentage of the shape's size (its bounding ball's radius).
                postRow("Size", \.post.glow.size, range: Glow.sizeRange, slider: 0.1...5,
                        scale: .logarithmic, percent: true, unit: "%")
                    .help("How far from the shape it reaches, as a share of the shape's size. Changing it starts the picture again")
                LabeledContent("Color") {
                    colourSwatch("Glow Color", \.post.glow.colour, range: Glow.colourRange)
                }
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
