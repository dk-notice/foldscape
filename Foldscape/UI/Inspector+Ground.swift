import SwiftUI

/// The ground (step 24b), in the Light tab under the sky: a matte level ground under the fractal,
/// off by default. Switching it on, or Touch Shape, puts it at the shape's lowest point
/// (`AppState+Ground`). Every change is one undo step.
extension Inspector {
    var groundSection: some View {
        InspectorSection(title: "Ground", isExpanded: $showsGround, reset: resetGround) {
            LabeledContent("") {
                Toggle("Show ground", isOn: Binding(
                    get: { state.scene.ground.isShown },
                    set: { shown in FileMenu.afterEditing { state.setGroundShown(shown) } }))
                    .help("A matte ground under the fractal, catching its shadows. Seen from above only.")
            }
            if state.scene.ground.isShown {
                numberRow("Height", \.ground.height, range: Ground.heightRange, slider: -5...5,
                          actionName: "Change Ground Height")
                LabeledContent("") {
                    Button("Touch Shape") { FileMenu.afterEditing { state.touchShape() } }
                        .controlSize(.small)
                        .help("Puts the ground at the shape's lowest point, after the fractal moved or changed")
                }
                LabeledContent("Color") {
                    colourSwatch("Ground Color", \.ground.colour, range: Ground.colourRange)
                }
                LabeledContent("Shape") {
                    Picker("Shape", selection: sceneValue(\.ground.shape, actionName: "Change Ground Shape")) {
                        Text("Endless").tag(Ground.Shape.endless)
                        Text("Disc").tag(Ground.Shape.disc)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .controlSize(.small)
                    .help("An endless ground to the horizon, or a disc centered under the fractal")
                }
                if state.scene.ground.shape == .disc {
                    numberRow("Radius", \.ground.radius, range: Ground.radiusRange, slider: 0.5...20,
                              scale: .logarithmic, actionName: "Change Ground Radius")
                }
            }
        }
    }

    /// Color, shape and radius back to their defaults; whether it shows and its height stay.
    private func resetGround() {
        var ground = Ground()
        ground.isShown = state.scene.ground.isShown
        ground.height = state.scene.ground.height
        state.set(\.ground, to: ground, actionName: "Reset Ground")
    }
}
