import SwiftUI

/// The lens: aperture and focus. Part of the scene, so every change is undoable (through
/// `AppState.set`). Both values are relative (see `Lens`); the readout below them gives
/// the focus distance in world units for the picture's camera (Custom Camera's while that is on).
extension Inspector {
    var lensSection: some View {
        InspectorSection(title: "Lens", isExpanded: $showsLens, reset: { state.set(\.lens, to: Lens(), actionName: "Reset Lens") },
                         status: InspectorStatus.lens(state.scene.lens),
                         marks: ["lens"]) {
            // Shown as a percentage: 1 % is a lens whose radius is a hundredth of the focus
            // distance, which already blurs the far background by tens of pixels; 2 % turns
            // most of the default view to soft patches, so the slider stops there.
            numberRow("Aperture", \.lens.aperture, range: Lens.apertureRange, bar: .aperture,
                      percent: true, unit: "%", format: lensFormat,
                      help: "How blurry things in front of and behind the focus get. 0: all sharp. A little makes the fractal look small, like a macro photo.")
                .marked("lens.aperture")
            numberRow("Focus", \.lens.focus, range: Lens.focusRange, slider: 0.1...10, scale: .logarithmic,
                      unit: "×", format: lensFormat,
                      help: "Where the picture is sharpest, as a multiple of the camera's distance: 1 is the target. Only shows with some Aperture.")
                .marked("lens.focus")
            row("Focus at", help: "How far from the camera the sharpest place is, in the scene's units.") {
                Text(focusDistance.formatted(.number.precision(.significantDigits(1...4))))
            }
            if state.scene.lens.aperture > 0 || state.filtersInspector {
                row("Bokeh", help: "Shape of the lens diaphragm: Circle for smooth round blur, or 5–9 blades for polygonal highlights.") {
                    ControlPicker("Bokeh", selection: sceneValue(\.lens.bokehBlades, actionName: "Change Bokeh"),
                                  Lens.bokehBladeOptions, title: Lens.bokehLabel(for:))
                    .labelsHidden()
                    .fixedSize()
                }
                .marked("lens.bokehBlades")
                if state.scene.lens.bokehBlades >= Lens.bokehBladeMinPolygon || state.filtersInspector {
                    numberRow("Bokeh angle", \.lens.bokehRotation, range: Lens.bokehRotationRange,
                              bar: .bokehRotation, unit: "°", format: .number.precision(.fractionLength(0)),
                              help: "Turns the polygonal bokeh blades around the lens axis.")
                        .marked("lens.bokehRotation")
                }
            }
            note("Double-click the picture to focus there.")
        }
    }

    /// How far from the picture's camera the sharpest place is.
    var focusDistance: Double {
        state.scene.lens.focusDistance(cameraDistance: state.activeViewportCamera.distance)
    }

    private var lensFormat: FloatingPointFormatStyle<Double> { .number.precision(.significantDigits(1...3)) }
}
