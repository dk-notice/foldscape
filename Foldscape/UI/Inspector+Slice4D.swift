import SwiftUI

/// 4D KIFS extension and 3D slice controls (step 55): adds a fourth coordinate `w` and 4D
/// rotation planes so animating one angle from 0° to 360° unfolds any shape continuously
/// inside-out without losing symmetry or collapsing.
extension Inspector {
    var slice4DSection: some View {
        let slice = state.scene.fractal.slice4D
        return InspectorSection(title: "4D Slice", isExpanded: $showsSlice4D, reset: {
            resetFractal(.slice4D, actionName: "Reset 4D Slice")
        }, marks: ["fractal.slice4D"]) {
            if let amount = slice.blendAmount {
                // Left by Keep Mix part-way through a 3D ↔ 4D crossfade; toggling Enable 4D slice
                // (or Reset) finishes the mix.
                note("Mixing \(Int((amount * 100).rounded())) % towards 4D")
                    .marked("fractal.slice4D.blendAmount")
            }
            toggleRow("Enable 4D slice", isOn: slice.isEnabled,
                      help: "Extends the fractal into a fourth dimension and shows a 3D slice through it, so animating one angle unfolds the shape inside-out.") { on in
                var updated = state.scene.fractal.slice4D
                updated.isEnabled = on
                updated.blendAmount = nil
                state.set(\.fractal.slice4D, to: updated,
                          actionName: on ? "Enable 4D Slice" : "Disable 4D Slice")
            }
            .marked("fractal.slice4D.isEnabled")

            if slice.isEnabled {
                numberRow("Unfold", \.fractal.slice4D.foldAngle, range: Slice4D.angleRange, bar: .slice4DAngle,
                          unit: "°", actionName: "Change 4D Unfold",
                          help: "Turns the fractal inside-out through the fourth dimension while keeping its 3D symmetry. Keying 0° to 360° makes a seamless loop.")
                    .marked("fractal.slice4D.foldAngle")
                numberRow("Slice W", \.fractal.slice4D.sliceW, range: Slice4D.sliceWRange, bar: .slice4DW,
                          actionName: "Change Slice W",
                          help: "Slides the 3D slice forward or back through the fourth dimension, changing the cross-section while keeping its 3D symmetry.")
                    .marked("fractal.slice4D.sliceW")
                numberRow("Center w", \.fractal.slice4D.centreW, range: Slice4D.centreWRange, bar: .slice4DCentreW,
                          actionName: "Change Center w",
                          help: "Where each copy shrinks along the fourth dimension. Gives the 4D shape thickness so slices stay solid; does nothing at Scale 1.")
                    .marked("fractal.slice4D.centreW")
                    .disabled(state.scene.fractal.scale == 1)
                numberRow("Slice XW", \.fractal.slice4D.xw, range: Slice4D.angleRange, bar: .slice4DAngle,
                          unit: "°", actionName: "Change Slice XW",
                          help: "Tilts the 3D slice between x and the fourth dimension. Keying 0° to 360° tumbles the 4D shape through a full loop.")
                    .marked("fractal.slice4D.xw")
                numberRow("Slice YW", \.fractal.slice4D.yw, range: Slice4D.angleRange, bar: .slice4DAngle,
                          unit: "°", actionName: "Change Slice YW",
                          help: "Tilts the 3D slice between y and the fourth dimension. Keying 0° to 360° tumbles the 4D shape through a full loop.")
                    .marked("fractal.slice4D.yw")
                numberRow("Slice ZW", \.fractal.slice4D.zw, range: Slice4D.angleRange, bar: .slice4DAngle,
                          unit: "°", actionName: "Change Slice ZW",
                          help: "Tilts the 3D slice between z and the fourth dimension. Keying 0° to 360° tumbles the 4D shape through a full loop.")
                    .marked("fractal.slice4D.zw")
            }
        }
    }
}
