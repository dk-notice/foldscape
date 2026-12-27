import SwiftUI

/// 4D KIFS extension and 3D slice controls (step 55): adds a fourth coordinate `w` and 4D
/// rotation planes so animating one angle from 0° to 360° unfolds any shape continuously
/// inside-out without losing symmetry or collapsing. Two rows of three number tiles (step 69c;
/// UI-024 of the inspector review).
extension Inspector {
    var slice4DSection: some View {
        let slice = state.scene.fractal.slice4D
        return InspectorSection(
            title: "4D Slice",
            isExpanded: $showsSlice4D,
            reset: { resetFractal(.slice4D, actionName: "Reset 4D Slice") },
            status: InspectorStatus.slice4D(slice),
            enable: SectionSwitch(
                isOn: slice.isEnabled,
                help: "Extends the fractal into a fourth dimension and shows a 3D slice through it, so animating one angle unfolds the shape inside-out.",
                mark: "fractal.slice4D.isEnabled"
            ) { on in
                state.set(\.fractal.slice4D.isEnabled, to: on,
                          actionName: on ? "Enable 4D Slice" : "Disable 4D Slice")
            },
            marks: ["fractal.slice4D"]
        ) {
            if slice.isEnabled || state.filtersInspector {
                ScrubFieldRow(marks: ["fractal.slice4D.foldAngle", "fractal.slice4D.sliceW", "fractal.slice4D.centreW"]) {
                    scrubField("Unfold", \.fractal.slice4D.foldAngle, range: Slice4D.angleRange, bar: .slice4DAngle,
                               unit: "°", actionName: "Change 4D Unfold",
                               help: "Turns the fractal inside-out through the fourth dimension while keeping its 3D symmetry. Keying 0° to 360° makes a seamless loop.")
                        .marked("fractal.slice4D.foldAngle")
                    scrubField("Slice W", \.fractal.slice4D.sliceW, range: Slice4D.sliceWRange, bar: .slice4DW,
                               help: "Slides the 3D slice forward or back through the fourth dimension, changing the cross-section while keeping its 3D symmetry.")
                        .marked("fractal.slice4D.sliceW")
                    scrubField("Center W", \.fractal.slice4D.centreW, range: Slice4D.centreWRange, bar: .slice4DCentreW,
                               help: "Where each copy shrinks along the fourth dimension. Gives the 4D shape thickness so slices stay solid; does nothing at Scale 1.")
                        .marked("fractal.slice4D.centreW")
                        .disabled(state.scene.fractal.scale == 1
                                  && !(state.scene.fractal.schedule.isEnabled && state.scene.fractal.schedule.scale != 1)
                                  && dimsInertControls)
                }
                ScrubFieldRow(marks: ["fractal.slice4D.xw", "fractal.slice4D.yw", "fractal.slice4D.zw"]) {
                    scrubField("Slice XW", \.fractal.slice4D.xw, range: Slice4D.angleRange, bar: .slice4DAngle,
                               unit: "°",
                               help: "Tilts the 3D slice between x and the fourth dimension. Keying 0° to 360° tumbles the 4D shape through a full loop.")
                        .marked("fractal.slice4D.xw")
                    scrubField("Slice YW", \.fractal.slice4D.yw, range: Slice4D.angleRange, bar: .slice4DAngle,
                               unit: "°",
                               help: "Tilts the 3D slice between y and the fourth dimension. Keying 0° to 360° tumbles the 4D shape through a full loop.")
                        .marked("fractal.slice4D.yw")
                    scrubField("Slice ZW", \.fractal.slice4D.zw, range: Slice4D.angleRange, bar: .slice4DAngle,
                               unit: "°",
                               help: "Tilts the 3D slice between z and the fourth dimension. Keying 0° to 360° tumbles the 4D shape through a full loop.")
                        .marked("fractal.slice4D.zw")
                }
            } else {
                tileNote("Turn on above to unfold and slice the fractal in 4D.")
            }
        }
    }
}
