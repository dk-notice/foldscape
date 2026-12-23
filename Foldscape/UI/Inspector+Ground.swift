import SwiftUI

/// The ground (step 24b), in the Light tab under the sky: a level ground under the fractal, matte
/// or with a shine (step 30b), flat or rippled (step 30c), off by default. Switching it on, or
/// Touch Shape, puts it at the shape's lowest point (`AppState+Ground`). Every change is one
/// undo step.
extension Inspector {
    var groundSection: some View {
        let ground = state.scene.ground
        return InspectorSection(
            title: "Ground",
            isExpanded: $showsGround,
            reset: resetGround,
            status: InspectorStatus.ground(ground),
            enable: SectionSwitch(
                isOn: ground.isShown,
                help: "A level ground under the fractal, catching its shadows and, when shiny, its reflection. Seen from above only.",
                mark: "ground.isShown",
                set: state.setGroundShown
            ),
            marks: ["ground"]
        ) {
            if ground.isShown || state.filtersInspector {
                numberRow("Height", \.ground.height, range: Ground.heightRange, bar: .groundHeight,
                          actionName: "Change Ground Height",
                          help: "Raises or lowers the ground. Touch Shape puts it just under the shape.")
                    .marked("ground.height")
                row("", help: "Moves the ground to touch the shape's lowest point, after you've moved or changed the fractal.") {
                    ControlButton("Touch Shape") { FileMenu.afterEditing { state.touchShape() } }
                        .controlSize(.small)
                }
                let colourHelp = "The ground's color. On a metal ground it tints the reflection too."
                row("Color", help: colourHelp) {
                    colourSwatch("Ground Color", \.ground.colour, range: Ground.colourRange, help: colourHelp)
                }
                .marked("ground.colour")
                numberRow("Roughness", \.ground.roughness, range: Ground.shineRange, bar: .groundRoughness,
                          actionName: "Change Ground Roughness",
                          help: Self.roughnessHelp)
                    .marked("ground.roughness")
                numberRow("Metal", \.ground.metal, range: Ground.shineRange, bar: .groundMetal,
                          actionName: "Change Ground Metal",
                          help: "0: stone or water, with a colorless reflection, strongest at a low angle. 1: metal, whose reflections take the ground's color.")
                    .marked("ground.metal")
                numberRow("Ripples", \.ground.ripples, range: Ground.ripplesRange, bar: .groundRipples,
                          actionName: "Change Ground Ripples",
                          help: "How steep the ripples are. 0: flat. They show best on a shiny ground, as water.")
                    .marked("ground.ripples")
                if ground.ripples > 0 || state.filtersInspector {
                    numberRow("Ripple size", \.ground.rippleSize, range: Ground.rippleSizeRange, bar: .groundRippleSize,
                              actionName: "Change Ground Ripple Size",
                              help: "How long the longest waves are. Small: a fine texture. Large: broad swells.")
                        .marked("ground.rippleSize")
                    row("Pattern", help: "Waves run one way, as wind raises them. Rings spread from under the fractal. Choppy has no direction.") {
                        ControlPicker("Pattern", selection: sceneValue(\.ground.ripplePattern, actionName: "Change Ground Ripple Pattern"),
                                      ["Waves": .waves, "Rings": .rings, "Choppy": .choppy])
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .fixedSize()
                        .controlSize(.small)
                    }
                    .marked("ground.ripplePattern")
                    if ground.ripplePattern != .rings || state.filtersInspector {
                        numberRow("Wind direction", \.ground.rippleAngle, range: Ground.rippleAngleRange,
                                  bar: .groundRippleAngle, unit: "°", actionName: "Change Wind Direction",
                                  help: "Compass heading the waves and choppy drift travel along. 0° runs along the world's x axis.")
                            .marked("ground.rippleAngle")
                    }
                    numberRow("Water drift", \.ground.ripplePhase, range: Ground.ripplePhaseRange,
                              bar: .groundRipplePhase, actionName: "Change Water Drift",
                              help: "Advances the ripples in wave cycles. Keyframe on the Timeline to animate flowing waves, expanding rings, or drifting water.")
                        .marked("ground.ripplePhase")
                }
                row("Shape", help: "An endless ground to the horizon, or a round disc centered under the fractal, like a stage.") {
                    ControlPicker("Shape", selection: sceneValue(\.ground.shape, actionName: "Change Ground Shape"),
                                  ["Endless": .endless, "Disc": .disc])
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .controlSize(.small)
                }
                .marked("ground.shape")
                if ground.shape == .disc || state.filtersInspector {
                    numberRow("Radius", \.ground.radius, range: Ground.radiusRange, bar: .groundRadius,
                              actionName: "Change Ground Radius",
                              help: "How far the disc reaches from its middle, under the fractal.")
                        .marked("ground.radius")
                }
            } else {
                note("Turn on above to add a ground under the shape.")
            }
        }
    }

    /// Color, roughness, metal, ripples (steepness, size, pattern), shape and radius back to their defaults; whether it
    /// shows and its height stay.
    private func resetGround() {
        state.change(\.ground, actionName: "Reset Ground") {
            let before = $0
            $0 = Ground()
            $0.isShown = before.isShown
            $0.height = before.height
        }
    }
}
