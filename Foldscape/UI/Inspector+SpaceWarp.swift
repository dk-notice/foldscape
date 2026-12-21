import SwiftUI

/// Pre-iteration space warps & infinite spatial mirroring/tiling (step 60): off-center sphere
/// inversion (Möbius / stereographic curl), global twist & bend, and infinite Mirror or Tile
/// domain repetition along any combination of X, Y, Z.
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
            toggleRow("Sphere inversion", isOn: warp.inversionEnabled,
                      help: "Turns space inside out around a movable sphere, bending rigid lattices into sweeping arches, ribs, shells, and coral spires.") {
                state.set(\.fractal.warp.inversionEnabled, to: $0,
                          actionName: $0 ? "Turn On Sphere Inversion" : "Turn Off Sphere Inversion")
            }
            .marked("fractal.warp.inversionEnabled")
            if warp.inversionEnabled || state.filtersInspector {
                numberRow("Radius", \.fractal.warp.inversionRadius,
                          range: SpaceWarp.inversionRadiusRange, bar: .inversionRadius,
                          actionName: "Change Inversion Radius",
                          help: "Radius of the inversion sphere. Larger values expand the inverted shell outward; smaller values pull it tightly around the center.")
                    .marked("fractal.warp.inversionRadius")
                xyzRows("Center", \.fractal.warp.inversionCenter,
                        range: SpaceWarp.inversionCenterRange, slider: SliderTravel.inversionCenter.range,
                        actionName: "Change Inversion Center", mark: "fractal.warp.inversionCenter",
                        help: "Center of the inversion sphere in fractal space. Moving it closer to the fractal curls nearby faces into tall arches and coral spires.")
            }

            numberRow("Twist", \.fractal.warp.twist, range: SpaceWarp.twistRange, bar: .warpTwist,
                      unit: "°", actionName: "Change Global Twist",
                      help: "Spirals the fractal around the warp axis (degrees per unit). 0 leaves the shape untwisted.")
                .marked("fractal.warp.twist")
            numberRow("Bend", \.fractal.warp.bend, range: SpaceWarp.bendRange, bar: .warpBend,
                      unit: "°", actionName: "Change Global Bend",
                      help: "Curves the fractal into a sweeping arch along the warp axis (degrees per unit). 0 leaves the shape straight.")
                .marked("fractal.warp.bend")
            if warp.twist != 0 || warp.bend != 0 || state.filtersInspector {
                row("Warp axis", help: "Axis that Twist spirals around and Bend curves along.") {
                    Picker("Warp axis", selection: sceneValue(\.fractal.warp.warpAxis, actionName: "Change Warp Axis")) {
                        ForEach(SpaceWarp.Axis.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .controlSize(.small)
                }
                .marked("fractal.warp.warpAxis")
            }

            row("Repeat", help: "Repeats the fractal infinitely along the chosen axes. Mirror reflects alternate cells seamlessly even when overlapping; Tile repeats identical copies (cleanest when spaced apart).") {
                Picker("Repeat", selection: sceneValue(\.fractal.warp.repeatMode, actionName: "Change Spatial Repeat")) {
                    ForEach(SpaceWarp.RepeatMode.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .controlSize(.small)
            }
            .marked("fractal.warp.repeatMode")

            if warp.repeatMode != .off || state.filtersInspector {
                row("Axes", help: "Which axes repeat infinitely. X and Z together build a wall-to-wall landscape; adding Y fills all 3D space.") {
                    HStack(spacing: 4) {
                        repeatAxisChip("X", \.fractal.warp.repeatX, isOn: warp.repeatX)
                        repeatAxisChip("Y", \.fractal.warp.repeatY, isOn: warp.repeatY)
                        repeatAxisChip("Z", \.fractal.warp.repeatZ, isOn: warp.repeatZ)
                    }
                    .frame(maxWidth: 120)
                }
                .marked("fractal.warp.repeatX", "fractal.warp.repeatY", "fractal.warp.repeatZ")

                xyzRows("Spacing", \.fractal.warp.repeatSpacing,
                        range: SpaceWarp.repeatSpacingRange, slider: SliderTravel.repeatSpacing.range,
                        actionName: "Change Repeat Spacing", mark: "fractal.warp.repeatSpacing",
                        help: "Distance between repeated cells along each axis. Smaller values fuse neighbors into continuous arches and columns; larger values space copies apart.",
                        disabled: (!warp.repeatX, !warp.repeatY, !warp.repeatZ))
            }

            if warp.repeatMode != .off || warp.inversionEnabled || state.filtersInspector {
                numberRow("Max distance", \.fractal.warp.maxMarchDistance,
                          range: SpaceWarp.maxMarchDistanceRange, bar: .maxMarchDistance,
                          actionName: "Change Max March Distance",
                          help: "How far rays march before reaching the sky when the warped fractal is unbounded (repeating landscapes or interior sphere inversion). Pair with Fog for a smooth horizon.")
                    .marked("fractal.warp.maxMarchDistance")
            }
        }
    }

    private func repeatAxisChip(_ label: String, _ keyPath: WritableKeyPath<SceneModel, Bool>, isOn: Bool) -> some View {
        Button { FileMenu.afterEditing { state.set(keyPath, to: !isOn, actionName: isOn ? "Disable Repeat \(label)" : "Enable Repeat \(label)") } } label: {
            quickChipLabel(label, isSelected: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Repeat \(label)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
