import SwiftUI

/// The ground (step 24b), in the Light tab under the sky: a level ground under the fractal, matte
/// or with a shine (step 30b), flat or rippled (step 30c), off by default. Switching it on, or
/// Touch Shape, puts it at the shape's lowest point (`AppState+Ground`). Every change is one
/// undo step.
extension Inspector {
    var groundSection: some View {
        InspectorSection(title: "Ground", isExpanded: $showsGround, reset: resetGround) {
            toggleRow("Show ground", isOn: state.scene.ground.isShown,
                      help: "A level ground under the fractal, catching its shadows. Seen from above only.",
                      set: state.setGroundShown)
            if state.scene.ground.isShown {
                numberRow("Height", \.ground.height, range: Ground.heightRange, bar: .groundHeight,
                          actionName: "Change Ground Height")
                LabeledContent("") {
                    Button("Touch Shape") { FileMenu.afterEditing { state.touchShape() } }
                        .controlSize(.small)
                        .help("Puts the ground at the shape's lowest point, after the fractal moved or changed")
                }
                LabeledContent("Color") {
                    colourSwatch("Ground Color", \.ground.colour, range: Ground.colourRange)
                }
                numberRow("Roughness", \.ground.roughness, range: Ground.shineRange, bar: .groundRoughness,
                          actionName: "Change Ground Roughness")
                    .help("1 is matte. Lower gives the ground a shine; at 0 it mirrors the sky and the shape.")
                numberRow("Metal", \.ground.metal, range: Ground.shineRange, bar: .groundMetal,
                          actionName: "Change Ground Metal")
                    .help("0 is stone or water: a colorless reflection, strongest at a low angle. 1 is metal: a mirror tinted by the ground's color.")
                numberRow("Ripples", \.ground.ripples, range: Ground.ripplesRange, bar: .groundRipples,
                          actionName: "Change Ground Ripples")
                    .help("How steep the ripples are. 0 is flat. They show best on a ground with a shine.")
                numberRow("Ripple size", \.ground.rippleSize, range: Ground.rippleSizeRange, bar: .groundRippleSize,
                          actionName: "Change Ground Ripple Size")
                    .help("The length of the longest waves")
                LabeledContent("Pattern") {
                    Picker("Pattern", selection: sceneValue(\.ground.ripplePattern, actionName: "Change Ground Ripple Pattern")) {
                        Text("Waves").tag(Ground.RipplePattern.waves)
                        Text("Rings").tag(Ground.RipplePattern.rings)
                        Text("Choppy").tag(Ground.RipplePattern.choppy)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .controlSize(.small)
                    .help("Waves run one way, as wind raises them. Rings spread from under the fractal. Choppy has no direction.")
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
                    numberRow("Radius", \.ground.radius, range: Ground.radiusRange, bar: .groundRadius,
                              actionName: "Change Ground Radius")
                }
            }
        }
    }

    /// Color, roughness, metal, ripples, shape and radius back to their defaults; whether it
    /// shows and its height stay.
    private func resetGround() {
        var ground = Ground()
        ground.isShown = state.scene.ground.isShown
        ground.height = state.scene.ground.height
        state.set(\.ground, to: ground, actionName: "Reset Ground")
    }
}
