import SwiftUI

/// The ground (step 24b), last on the World tab, on number tiles since step 71-2: a level ground under the fractal, matte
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
                // Ready-made grounds first (step 86); not settings, so hidden with "only
                // animated" on. Then where it is and how far it reaches, then what it is made
                // of, then its ripples last, so the rows they add push nothing else down.
                if !state.filtersInspector {
                    // Two rows of three: more names in one are cut short at the inspector's narrowest.
                    VStack(spacing: 5) {
                        HStack(spacing: 4) {
                            ForEach(GroundRecipe.all.prefix(3), id: \.name) { groundRecipeButton($0, ground) }
                        }
                        HStack(spacing: 4) {
                            ForEach(GroundRecipe.all.dropFirst(3), id: \.name) { groundRecipeButton($0, ground) }
                        }
                    }
                }
                ScrubFieldRow(marks: ["ground.height"]) {
                    // No natural range (the shape may stand anywhere), so no bar: a fixed
                    // amount a point, as Placement's Position.
                    scrubField("Height", \.ground.height, range: Ground.heightRange,
                               bar: SliderTravel(range: Ground.heightRange), showsBar: false,
                               scrubPerPoint: Self.positionPerPoint, nudgeAmount: Self.positionNudge,
                               owner: "Ground",
                               help: "Raises or lowers the ground. Touch Shape puts it just under the shape.")
                        .marked("ground.height")
                    if !state.filtersInspector {
                        tileButton("Touch Shape", help: "Moves the ground to touch the shape's lowest point, after you've moved or changed the fractal.") {
                            state.touchShape()
                        }
                    }
                }
                ScrubFieldRow(marks: ["ground.shape", "ground.radius", "ground.edgeFade"]) {
                    controlTile("Shape", help: "An endless ground to the horizon, or a round disc centered under the fractal, like a stage.") {
                        ControlPicker("Shape", selection: sceneValue(\.ground.shape, actionName: "Change Ground Shape"),
                                      ["Endless": .endless, "Disc": .disc])
                        .pickerStyle(.segmented)
                    }
                    .marked("ground.shape")
                    // In place for an endless ground too, where it does nothing: appearing,
                    // it would squeeze the Shape tile under the pointer.
                    scrubField("Radius", \.ground.radius, range: Ground.radiusRange, bar: .groundRadius,
                               owner: "Ground",
                               help: "How far the disc reaches from its middle, under the fractal. Grayed out for an endless ground.")
                        .disabled(ground.shape != .disc && dimsInertControls)
                        .marked("ground.radius")
                    scrubField("Edge fade", \.ground.edgeFade, range: Ground.edgeFadeRange, bar: .groundEdgeFade,
                               owner: "Ground",
                               help: "Softens the disc's rim: the share of its radius, in from the edge, over which it fades into the backdrop. 0: a hard edge. Grayed out for an endless ground.")
                        .disabled(ground.shape != .disc && dimsInertControls)
                        .marked("ground.edgeFade")
                }
                let colourHelp = "The ground's color. On a metal ground it tints the reflection too."
                ScrubFieldRow(marks: ["ground.colour", "ground.roughness", "ground.metal"]) {
                    colourTile("Color", title: "Ground Color", \.ground.colour, range: Ground.colourRange,
                               help: colourHelp)
                        .marked("ground.colour")
                    scrubField("Roughness", \.ground.roughness, range: Ground.shineRange, bar: .groundRoughness,
                               owner: "Ground", help: Self.roughnessHelp)
                        .marked("ground.roughness")
                    scrubField("Metal", \.ground.metal, range: Ground.shineRange, bar: .groundMetal,
                               owner: "Ground",
                               help: "0: stone or water, with a colorless reflection, strongest at a low angle. 1: metal, whose reflections take the ground's color.")
                        .marked("ground.metal")
                }
                ScrubFieldRow(marks: ["ground.ripples", "ground.rippleSize"]) {
                    scrubField("Ripples", \.ground.ripples, range: Ground.ripplesRange, bar: .groundRipples,
                               owner: "Ground",
                               help: "How steep the ripples are. 0: flat. They show best on a shiny ground, as water.")
                        .marked("ground.ripples")
                    // In place at Ripples 0, so the Ripples tile keeps its width while it is
                    // scrubbed up from 0.
                    scrubField("Ripple size", \.ground.rippleSize, range: Ground.rippleSizeRange,
                               bar: .groundRippleSize,
                               actionName: "Change Ground Ripple Size", resetName: "Reset Ground Ripple Size",
                               help: "How long the longest waves are. Small: a fine texture. Large: broad swells. Grayed out while Ripples is 0.")
                        .disabled(ground.ripples <= 0 && dimsInertControls)
                        .marked("ground.rippleSize")
                }
                if ground.ripples > 0 || state.filtersInspector {
                    ScrubFieldRow(marks: ["ground.ripplePattern"]) {
                        controlTile("Pattern", help: "Waves run one way, as wind raises them. Rings spread from under the fractal. Choppy has no direction.") {
                            ControlPicker("Pattern", selection: sceneValue(\.ground.ripplePattern, actionName: "Change Ground Ripple Pattern"),
                                          ["Waves": .waves, "Rings": .rings, "Choppy": .choppy])
                            .pickerStyle(.segmented)
                        }
                        .marked("ground.ripplePattern")
                    }
                    ScrubFieldRow(marks: ["ground.rippleAngle", "ground.ripplePhase"]) {
                        // Rings spread from the middle and have no heading: dimmed there, not
                        // hidden, so Water drift's tile stays where it is.
                        scrubField("Wind direction", \.ground.rippleAngle, range: Ground.rippleAngleRange,
                                   bar: .groundRippleAngle, unit: "°",
                                   actionName: "Change Wind Direction", resetName: "Reset Wind Direction",
                                   help: "Compass heading the waves and choppy drift travel along. 0° runs along the world's x axis. Grayed out for Rings, which spread from the middle.")
                            .disabled(ground.ripplePattern == .rings && dimsInertControls)
                            .marked("ground.rippleAngle")
                        scrubField("Water drift", \.ground.ripplePhase, range: Ground.ripplePhaseRange,
                                   bar: .groundRipplePhase,
                                   actionName: "Change Water Drift", resetName: "Reset Water Drift",
                                   help: "Advances the ripples in wave cycles. Keyframe on the Timeline to animate flowing waves, expanding rings, or drifting water.")
                            .marked("ground.ripplePhase")
                    }
                }
            } else {
                tileNote("Turn on above to add a ground under the shape.")
            }
        }
    }

    /// Makes the ground of a recipe in one undo step; where it is and its shape stay.
    private func groundRecipeButton(_ recipe: GroundRecipe, _ ground: Ground) -> some View {
        let isSelected = ground.matches(recipe)
        return ControlButton(recipe.name, value: isSelected ? "selected" : nil, action: {
            FileMenu.afterEditing {
                state.change(\.ground, actionName: "\(recipe.name) Ground") { $0 = $0.made(of: recipe) }
            }
        }) {
            quickChipLabel(recipe.name, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .help(recipe.help)
        .accessibilityLabel(recipe.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Color, roughness, metal, ripples (steepness, size, pattern), shape, radius and edge fade back to their defaults; whether it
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
