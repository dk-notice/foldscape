import SwiftUI

/// The lens: aperture and focus. Part of the scene, so every change is undoable (through
/// `AppState.set`). Both values are relative (see `Lens`); the readout below them gives
/// the focus distance in world units for the picture's camera (Custom Camera's while that is on).
/// Two rows of number tiles (step 72-1).
extension Inspector {
    var lensSection: some View {
        let lens = state.scene.lens
        return InspectorSection(title: "Lens", isExpanded: $showsLens, reset: { state.set(\.lens, to: Lens(), actionName: "Reset Lens") },
                         status: InspectorStatus.lens(lens),
                         marks: ["lens"]) {
            ScrubFieldRow(marks: ["lens.aperture", "lens.focus"]) {
                // Shown as a percentage: 1 % is a lens whose radius is a hundredth of the focus
                // distance, which already blurs the far background by tens of pixels; 2 % turns
                // most of the default view to soft patches, so the bar stops there.
                ScrubField(label: "Aperture", value: aperturePercent, travel: .aperture,
                           help: "How blurry things in front of and behind the focus get. 0: all sharp. A little makes the fractal look small, like a macro photo.",
                           format: lensFormat, defaultValue: Self.defaultScene.lens.aperture * 100,
                           onReset: { state.set(\.lens.aperture, to: Self.defaultScene.lens.aperture, actionName: "Reset Aperture") },
                           onDrag: drag("Change Aperture"), unit: "%")
                    .marked("lens.aperture")
                scrubField("Focus", \.lens.focus, range: Lens.focusRange,
                           bar: SliderTravel(range: 0.1...10, scale: .logarithmic), unit: "×", format: lensFormat,
                           help: "Where the picture is sharpest, as a multiple of the camera's distance: 1 is the target. Only shows with some Aperture.")
                    .marked("lens.focus")
            }
            tileReadout("Focus at", focusDistance.formatted(.number.precision(.significantDigits(1...4))),
                        help: "How far from the camera the sharpest place is, in the scene's units.")
            // In place whatever Aperture is, so the tiles above keep their place while it is
            // scrubbed up from 0 (as fog's Directionality beside Light shafts).
            ScrubFieldRow(marks: ["lens.bokehBlades", "lens.bokehRotation"]) {
                menuTile("Bokeh", title: Lens.bokehLabel(for: lens.bokehBlades),
                         current: Lens.bokehLabel(for: lens.bokehBlades),
                         help: "Shape of the lens diaphragm: Circle for smooth round blur, or 5–9 blades for polygonal highlights. Grayed out while Aperture is 0.",
                         items: Lens.bokehBladeOptions.map { blades in
                             .option(ControlOption(title: Lens.bokehLabel(for: blades)) {
                                 FileMenu.afterEditing {
                                     state.set(\.lens.bokehBlades, to: blades, actionName: "Change Bokeh")
                                 }
                             })
                         })
                    .disabled(lens.aperture <= 0 && dimsInertControls)
                    .marked("lens.bokehBlades")
                scrubField("Bokeh angle", \.lens.bokehRotation, range: Lens.bokehRotationRange,
                           bar: .bokehRotation, unit: "°", format: .number.precision(.fractionLength(0)),
                           help: "Turns the polygonal bokeh blades around the lens axis. Grayed out while Bokeh is Circle or Aperture is 0.")
                    .disabled((lens.aperture <= 0 || lens.bokehBlades < Lens.bokehBladeMinPolygon) && dimsInertControls)
                    .marked("lens.bokehRotation")
            }
            tileNote("Double-click the picture to focus there.")
            if !state.filtersInspector {
                postLink.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    /// Aperture as a percentage of the focus distance.
    private var aperturePercent: Binding<Double> {
        Binding(get: { state.scene.lens.aperture * 100 },
                set: { state.set(\.lens.aperture, to: ($0 / 100).clamped(to: Lens.apertureRange), actionName: "Change Aperture") })
    }

    /// What a lens does to the finished picture is in Post's Optics section, where a change
    /// never restarts the render: the Lens section points there instead of repeating those rows.
    private var postLink: some View {
        ControlButton("Lens Effects on Post", action: {
            FileMenu.afterEditing {
                showsPostOptics = true
                state.workspace.inspectorTab = .post
            }
        }) {
            Text("Distortion, aberration, vignette: Post → Optics")
        }
        .buttonStyle(.link)
        .controlSize(.small)
        .help("Opens Post with its Optics section open, where Lens distortion, Chromatic aberration, Depth aberration and Vignette are. Changes nothing in the scene.")
    }

    /// How far from the picture's camera the sharpest place is.
    var focusDistance: Double {
        state.scene.lens.focusDistance(cameraDistance: state.activeViewportCamera.distance)
    }

    private var lensFormat: FloatingPointFormatStyle<Double> { .number.precision(.significantDigits(1...3)) }
}
