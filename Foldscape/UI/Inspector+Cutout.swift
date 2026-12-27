import SwiftUI

/// Post-iteration geode cutout (step 54): cracks the finished fractal open with a flat cutting
/// plane (Slice) or scoops out a concave cavity (Sphere) to expose lit and emissive interiors.
/// A typed azimuth wraps round −180…180 (270 → −90), matching camera yaw and light azimuth.
extension Inspector {
    var cutoutSection: some View {
        let cutout = state.scene.fractal.cutout
        return InspectorSection(title: "Cutout", isExpanded: $showsCutout, reset: {
            resetFractal(.cutout, actionName: "Reset Cutout")
        }, status: InspectorStatus.cutout(cutout), marks: ["fractal.cutout"]) {
            // The mode is the whole first row, with no label of its own (step 69c; UI-025 of
            // the inspector review). Off shows it alone; Slice and Sphere each add two rows,
            // so switching between them doesn't move what is below.
            // Three buttons, since the system's segmented control keeps its own width.
            ScrubFieldRow {
                ForEach(Cutout.Kind.allCases, id: \.self) { kind in
                    ControlButton(kind.name, value: cutout.kind == kind ? "selected" : nil, action: {
                        FileMenu.afterEditing { state.set(\.fractal.cutout.kind, to: kind, actionName: "Change Cutout") }
                    }) {
                        quickChipLabel(kind.name, isSelected: cutout.kind == kind)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cutout \(kind.name)")
                    .accessibilityAddTraits(cutout.kind == kind ? .isSelected : [])
                }
            }
            .help("Cuts away part of the finished fractal to look inside it. Off keeps the whole shape; Slice cuts it flat; Sphere scoops out a round bowl.")
            .marked("fractal.cutout.kind")

            if cutout.kind == .slice || state.filtersInspector {
                ScrubFieldRow(marks: ["fractal.cutout.azimuth", "fractal.cutout.elevation"]) {
                    scrubField("Azimuth", \.fractal.cutout.azimuth, range: Cutout.azimuthRange,
                               bar: SliderTravel(range: Cutout.azimuthRange), unit: "°",
                               actionName: "Change Cutout Azimuth", clamp: Cutout.wrappedAzimuth,
                               help: "Swings which direction the exposed slice faces around the vertical axis.")
                        .marked("fractal.cutout.azimuth")
                    scrubField("Elevation", \.fractal.cutout.elevation, range: Cutout.elevationRange,
                               bar: SliderTravel(range: Cutout.elevationRange), unit: "°",
                               actionName: "Change Cutout Elevation",
                               help: "Tilts the cutting plane up or down: 0 is vertical, 90 slices the top off flat.")
                        .marked("fractal.cutout.elevation")
                }
                ScrubFieldRow(marks: ["fractal.cutout.offset"]) {
                    scrubField("Offset", \.fractal.cutout.offset, range: Cutout.offsetRange, bar: .cutoutOffset,
                               actionName: "Change Cutout Offset",
                               help: "Slides the cutting plane forward or back along its facing direction. 0 slices right through the middle; higher leaves more of the front.")
                        .marked("fractal.cutout.offset")
                    if cutout.kind == .slice, !state.filtersInspector {
                        tileButton("Face Camera", help: "Aims the slice toward your current view, keeping its Offset.") {
                            state.change(\.fractal.cutout, actionName: "Aim Cutout at Camera") {
                                $0 = $0.facingCamera(state.activeViewportCamera, placement: state.scene.placement)
                            }
                        }
                        tileButton("Flip Side", help: "Swaps which half of the shape is kept: the same plane, seen from the other side.") {
                            state.change(\.fractal.cutout, actionName: "Flip Cutout") { $0 = $0.flipped() }
                        }
                    }
                }
            }
            if cutout.kind == .sphere || state.filtersInspector {
                xyzTiles("Center", \.fractal.cutout.center, range: Cutout.centerRange, bar: .cutoutCenter,
                         actionName: "Change Cutout Center", mark: "fractal.cutout.center",
                         help: "Where the spherical cavity sits inside the fractal. Moving it to the front opens a bowl into the interior.")
                ScrubFieldRow(marks: ["fractal.cutout.radius"]) {
                    scrubField("Radius", \.fractal.cutout.radius, range: Cutout.radiusRange, bar: .cutoutRadius,
                               actionName: "Change Cutout Radius",
                               help: "How wide a spherical cavity to scoop out of the fractal. 0 removes nothing.")
                        .marked("fractal.cutout.radius")
                    if cutout.kind == .sphere, !state.filtersInspector {
                        tileButton("Scoop Front", help: "Places the bowl on the camera-facing side of the shape, keeping its Radius.") {
                            state.change(\.fractal.cutout, actionName: "Scoop Front") {
                                $0 = $0.scoopingFront(of: state.scene.fractal, camera: state.activeViewportCamera,
                                                      placement: state.scene.placement)
                            }
                        }
                        tileButton("To Origin", help: "Moves the bowl's center back to the middle of the fractal, keeping its Radius.") {
                            state.set(\.fractal.cutout.center, to: .zero, actionName: "Center Cutout")
                        }
                    }
                }
            }
            if cutout.kind != .off, !state.filtersInspector {
                // The cut's own color and shine are on the Surface tab (step 64b).
                ControlButton("Edit Cut Face in Surface", action: {
                    FileMenu.afterEditing {
                        showsCutFace = true
                        state.workspace.inspectorTab = .surface
                    }
                }) {
                    Text("Edit Cut Face in Surface →")
                }
                .buttonStyle(.link)
                .controlSize(.small)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .help("Opens Surface → Cut Face, where the exposed cross-section gets its own color, shine and glow. Changes nothing in the scene.")
            }
        }
    }

    /// A button as wide as a number tile, for a row that mixes the two. It waits for a
    /// half-typed number (`FileMenu.afterEditing`) before `action`, which records the undo step.
    private func tileButton(_ title: String, help: String, action: @escaping () -> Void) -> some View {
        ControlButton(title, action: { FileMenu.afterEditing(action) }) {
            Text(title).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity)
        }
        .controlSize(.small)
        .frame(maxWidth: .infinity)
        .help(help)
    }
}
