import SwiftUI

/// Post-iteration geode cutout (step 54): cracks the finished fractal open with a flat cutting
/// plane (Slice) or scoops out a concave cavity (Sphere) to expose lit and emissive interiors.
extension Inspector {
    var cutoutSection: some View {
        let cutout = state.scene.fractal.cutout
        return InspectorSection(title: "Cutout", isExpanded: $showsCutout, reset: {
            resetFractal(.cutout, actionName: "Reset Cutout")
        }, status: InspectorStatus.cutout(cutout), marks: ["fractal.cutout"]) {
            row("Mode", help: "Cuts away part of the finished fractal to look inside it. Off keeps the whole shape; Slice cuts it flat; Sphere scoops out a round bowl.") {
                Picker("Mode", selection: sceneValue(\.fractal.cutout.kind, actionName: "Change Cutout")) {
                    ForEach(Cutout.Kind.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .controlSize(.small)
            }
            .marked("fractal.cutout.kind")

            if cutout.kind == .slice || state.filtersInspector {
                numberRow("Offset", \.fractal.cutout.offset, range: Cutout.offsetRange, bar: .cutoutOffset,
                          actionName: "Change Cutout Offset",
                          help: "Slides the cutting plane forward or back along its facing direction. 0 slices right through the middle; higher leaves more of the front.")
                    .marked("fractal.cutout.offset")
                numberRow("Azimuth", value: cutoutAzimuth, bar: SliderTravel(range: Cutout.azimuthRange), unit: "°",
                          actionName: "Change Cutout Azimuth",
                          defaultValue: Self.defaultScene.fractal.cutout.azimuth,
                          onReset: { state.set(\.fractal.cutout.azimuth, to: Self.defaultScene.fractal.cutout.azimuth, actionName: "Reset Cutout Azimuth") },
                          help: "Swings which direction the exposed slice faces around the vertical axis.")
                    .marked("fractal.cutout.azimuth")
                numberRow("Elevation", \.fractal.cutout.elevation, range: Cutout.elevationRange,
                          slider: Cutout.elevationRange, unit: "°", actionName: "Change Cutout Elevation",
                          help: "Tilts the cutting plane up or down: 0 is vertical, 90 slices the top off flat.")
                    .marked("fractal.cutout.elevation")
                row("", help: "Face Camera aims the slice toward your current view; Flip swaps which half of the shape is kept.") {
                    HStack(spacing: 6) {
                        Button("Face Camera") {
                            FileMenu.afterEditing {
                                let aimed = state.scene.fractal.cutout.facingCamera(
                                    state.activeViewportCamera, placement: state.scene.placement)
                                state.set(\.fractal.cutout, to: aimed, actionName: "Aim Cutout at Camera")
                            }
                        }
                        Button("Flip") {
                            FileMenu.afterEditing {
                                state.set(\.fractal.cutout, to: state.scene.fractal.cutout.flipped(),
                                          actionName: "Flip Cutout")
                            }
                        }
                    }
                    .controlSize(.small)
                }
            }
            if cutout.kind == .sphere || state.filtersInspector {
                numberRow("Radius", \.fractal.cutout.radius, range: Cutout.radiusRange, bar: .cutoutRadius,
                          actionName: "Change Cutout Radius",
                          help: "How wide a spherical cavity to scoop out of the fractal. 0 removes nothing.")
                    .marked("fractal.cutout.radius")
                xyzRows("Center", \.fractal.cutout.center, range: Cutout.centerRange,
                        slider: SliderTravel.cutoutCenter.range, actionName: "Change Cutout Center",
                        mark: "fractal.cutout.center",
                        help: "Where the spherical cavity sits inside the fractal. Moving it to the front opens a bowl into the interior.")
                row("", help: "Scoop Front places the bowl on the camera-facing side of the shape; Center moves it to the origin.") {
                    HStack(spacing: 6) {
                        Button("Scoop Front") {
                            FileMenu.afterEditing {
                                let scooped = state.scene.fractal.cutout.scoopingFront(
                                    of: state.scene.fractal, camera: state.activeViewportCamera, placement: state.scene.placement)
                                state.set(\.fractal.cutout, to: scooped, actionName: "Scoop Front")
                            }
                        }
                        Button("Center") {
                            FileMenu.afterEditing {
                                state.set(\.fractal.cutout.center, to: .zero, actionName: "Center Cutout")
                            }
                        }
                    }
                    .controlSize(.small)
                }
            }
        }
    }

    /// Typed azimuth wraps round −180…180 (270 → −90), matching camera yaw and light azimuth.
    private var cutoutAzimuth: Binding<Double> {
        sceneValue(\.fractal.cutout.azimuth, actionName: "Change Cutout Azimuth", clamp: Cutout.wrappedAzimuth)
    }
}
