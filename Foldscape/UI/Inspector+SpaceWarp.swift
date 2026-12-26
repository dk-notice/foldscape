import SwiftUI

/// Pre-iteration space warps & infinite spatial mirroring (step 60): off-center sphere
/// inversion (Möbius / stereographic curl), global twist & bend, and infinite Mirror
/// domain repetition along any combination of X, Y, Z. Laid out as number tiles in step 69c.
extension Inspector {
    var spaceWarpSection: some View {
        let warp = state.scene.fractal.warp
        return InspectorSection(
            title: "Space Warp",
            isExpanded: $showsSpaceWarp,
            reset: { resetFractal(.spaceWarp, actionName: "Reset Space Warp") },
            status: InspectorStatus.spaceWarp(warp),
            marks: ["fractal.warp"]
        ) {
            // Three groups, in an order where showing one never parts another's switch from
            // its numbers (step 69c; UI-023 of the inspector review).
            ScrubFieldRow(marks: ["fractal.warp.twist", "fractal.warp.bend", "fractal.warp.warpAxis"]) {
                scrubField("Twist", \.fractal.warp.twist, range: SpaceWarp.twistRange, bar: .warpTwist,
                           unit: "°", actionName: "Change Global Twist",
                           help: "Spirals the fractal around the warp axis (degrees per unit). 0 leaves the shape untwisted. The tile scrubs to ±90°; type a number for more.")
                    .marked("fractal.warp.twist")
                scrubField("Bend", \.fractal.warp.bend, range: SpaceWarp.bendRange, bar: .warpBend,
                           unit: "°", actionName: "Change Global Bend",
                           help: "Curves the fractal into a sweeping arch along the warp axis (degrees per unit). 0 leaves the shape straight. The tile scrubs to ±45°; type a number for more.")
                    .marked("fractal.warp.bend")
                controlTile("Warp Axis", help: "Axis that Twist spirals around and Bend curves along. Does nothing while both are 0.") {
                    ControlPicker("Warp Axis", selection: sceneValue(\.fractal.warp.warpAxis, actionName: "Change Warp Axis"),
                                  SpaceWarp.Axis.allCases, title: \.name)
                        .pickerStyle(.segmented)
                        // The buttons are taller than a tile's number: taken back here, so
                        // the tile is no taller than Twist's and Bend's beside it.
                        .padding(.vertical, -2)
                }
                .marked("fractal.warp.warpAxis")
            }

            ScrubFieldRow(marks: ["fractal.warp.inversionEnabled", "fractal.warp.inversionRadius"]) {
                foldSwitch("Sphere Inversion", isOn: warp.inversionEnabled,
                           help: "Turns space inside out around a movable sphere, bending rigid lattices into sweeping arches, ribs, shells, and coral spires.") {
                    state.set(\.fractal.warp.inversionEnabled, to: $0,
                              actionName: $0 ? "Turn On Sphere Inversion" : "Turn Off Sphere Inversion")
                }
                .marked("fractal.warp.inversionEnabled")
                if warp.inversionEnabled || state.filtersInspector {
                    scrubField("Radius", \.fractal.warp.inversionRadius,
                               range: SpaceWarp.inversionRadiusRange, bar: .inversionRadius,
                               actionName: "Change Inversion Radius",
                               help: "Radius of the inversion sphere. Larger values expand the inverted shell outward; smaller values pull it tightly around the center.")
                        .marked("fractal.warp.inversionRadius")
                } else {
                    tileGap
                }
            }
            if warp.inversionEnabled || state.filtersInspector {
                xyzTiles("Center", \.fractal.warp.inversionCenter,
                         range: SpaceWarp.inversionCenterRange, bar: .inversionCenter,
                         actionName: "Change Inversion Center", mark: "fractal.warp.inversionCenter",
                         help: "Center of the inversion sphere in fractal space. Moving it closer to the fractal curls nearby faces into tall arches and coral spires.")
            }

            groupHeading("Mirror Repeat", marks: ["fractal.warp.repeatMode", "fractal.warp.repeatX",
                                                  "fractal.warp.repeatY", "fractal.warp.repeatZ",
                                                  "fractal.warp.repeatSpacing"])
            groupRows(marks: ["fractal.warp.repeatMode", "fractal.warp.repeatX",
                              "fractal.warp.repeatY", "fractal.warp.repeatZ",
                              "fractal.warp.repeatSpacing"]) {
                // The three buttons are the switch: none on is no repetition (the Off / Mirror
                // row before step 69c). Files still keep a mode beside the three flags, so the
                // mode's mark is on each button.
                ScrubFieldRow(marks: ["fractal.warp.repeatMode", "fractal.warp.repeatX",
                                      "fractal.warp.repeatY", "fractal.warp.repeatZ"]) {
                    repeatAxisButton(.x, mark: "fractal.warp.repeatX")
                    repeatAxisButton(.y, mark: "fractal.warp.repeatY")
                    repeatAxisButton(.z, mark: "fractal.warp.repeatZ")
                }
                // An axis that doesn't repeat keeps its spacing, dimmed (`dimsInertControls` keeps
                // it live when the clip has keys or the Mixer a scene B).
                xyzTiles("Spacing", \.fractal.warp.repeatSpacing,
                         range: SpaceWarp.repeatSpacingRange, bar: .repeatSpacing,
                         actionName: "Change Repeat Spacing", mark: "fractal.warp.repeatSpacing",
                         help: "Distance between repeated cells along this axis. Smaller values fuse neighbors into continuous arches and columns; larger values space copies apart. Dimmed while its axis doesn't repeat.",
                         disabled: SpaceWarp.Axis.allCases.map { !warp.repeats($0) && dimsInertControls })
            }

            // One limit for both of the warps that make the shape endless.
            if warp.isTiled || warp.inversionEnabled || state.filtersInspector {
                ScrubFieldRow(marks: ["fractal.warp.maxMarchDistance"]) {
                    scrubField("Max Distance", \.fractal.warp.maxMarchDistance,
                               range: SpaceWarp.maxMarchDistanceRange, bar: .maxMarchDistance,
                               actionName: "Change Max March Distance",
                               help: "How far rays march before reaching the sky when the warped fractal is unbounded (repeating landscapes or interior sphere inversion). Pair with Fog for a smooth horizon. It leaves the spacing alone.")
                        .marked("fractal.warp.maxMarchDistance")
                }
                if warp.isTiled, warp.inversionEnabled { sharedNote("Shared by Sphere Inversion and Mirror Repeat") }
            }
        }
    }

    /// One of Mirror Repeat's three buttons, as wide as the spacing tile under it.
    private func repeatAxisButton(_ axis: SpaceWarp.Axis, mark: String) -> some View {
        let isOn = state.scene.fractal.warp.repeats(axis)
        return ControlButton("Repeat \(axis.name)", isOn: isOn, action: {
            FileMenu.afterEditing {
                state.change(\.fractal.warp, actionName: isOn ? "Turn Off Repeat \(axis.name)" : "Turn On Repeat \(axis.name)") {
                    $0 = $0.togglingRepeat(axis)
                }
            }
        }) {
            quickChipLabel(axis.name, isSelected: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Repeat \(axis.name)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .help("Repeats the fractal without end along \(axis.name), each cell a mirror image of the one beside it, so neighbors join seamlessly. X and Z together build a wall-to-wall landscape; adding Y fills all of space. With all three off nothing repeats.")
        .marked(["fractal.warp.repeatMode", mark])
    }
}
