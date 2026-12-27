import SwiftUI

/// The base shape the fold stack is carved from: its kind, then one row of number tiles with
/// only that kind's numbers (step 69a-1): its size, its thickness (cylinder, ring and slab) and
/// its rounding (called Bevel for the beveled box; none for the ring or the sphere).
extension Inspector {
    var baseShapeSection: some View {
        let shape = state.scene.fractal.shape
        return InspectorSection(title: "Base Shape", isExpanded: $showsBaseShape, reset: {
            resetFractal(.baseShape, actionName: "Reset Base Shape")
        }, status: InspectorStatus.baseShape(state.scene.fractal), marks: ["fractal.shape", "fractal.shapeMorph"]) {
            ScrubFieldRow(marks: ["fractal.shape.kind"]) {
                controlTile("Shape", help: "The small solid every copy of the fractal is made of. At high Iterations it's too small to see: set Iterations to 2 to watch it.") {
                    ControlPicker("Shape", selection: shapeKind,
                                  BaseShape.Kind.allCases, title: \.name)
                }
                .marked("fractal.shape.kind")
            }
            // With "only animated" on, every number shows that changes in the clip, the
            // ones this kind doesn't use among them.
            ScrubFieldRow(marks: ["fractal.shape.size", "fractal.shape.thickness", "fractal.shape.rounding"]) {
                scrubField(shape.kind == .cylinder || shape.kind == .ring || shape.kind == .sphere ? "Radius" : "Size", \.fractal.shape.size,
                           range: BaseShape.sizeRange, bar: SliderTravel(range: BaseShape.sizeRange),
                           help: shape.kind == .ring ? "How wide the ring is, from its middle to the middle of its tube."
                               : shape.kind == .sphere ? "How big the ball is, from its middle to its surface. Bigger balls overlap and merge into a heavier shape; smaller ones leave more gaps."
                               : "How big the base solid is. Bigger copies overlap and merge into a heavier shape; smaller ones leave more gaps.")
                    .marked("fractal.shape.size")
                if shape.kind.usesThickness || state.filtersInspector {
                    scrubField(shape.kind == .ring ? "Tube Radius" : shape.kind == .cylinder ? "Height" : "Thickness",
                               \.fractal.shape.thickness,
                               range: BaseShape.thicknessRange, bar: SliderTravel(range: 0.01...1),
                               help: shape.kind == .ring ? "How fat the ring is: a thin wire at the low end, a chunky doughnut at the high end." : shape.kind == .cylinder ? "How tall the cylinder is, from its middle to its end." : "How thick the slab is, from its middle to its top.")
                        .marked("fractal.shape.thickness")
                }
                if shape.kind.usesRounding || state.filtersInspector {
                    // Scrubbed only as far as it does anything (`BaseShape.roundingLimit`). When
                    // shown on a kind without rounding under Only Animated, keep the full range so
                    // scrubbing a box↔sphere clip still works.
                    let roundingUpper = shape.kind.usesRounding
                        ? shape.roundingLimit.clamped(to: 0.01...BaseShape.roundingRange.upperBound)
                        : BaseShape.roundingRange.upperBound
                    scrubField(shape.kind == .bevelledBox ? "Bevel" : "Rounding", \.fractal.shape.rounding,
                               range: BaseShape.roundingRange,
                               bar: SliderTravel(range: 0...roundingUpper),
                               help: shape.kind == .bevelledBox ? "Cuts the box's edges off flat, wider as it grows. 0 keeps them sharp." : "Rounds off the base solid's edges, more as it grows. 0 keeps them sharp; past the shape's smallest number more changes nothing.")
                        .marked("fractal.shape.rounding")
                }
            }
            if let morph = state.scene.fractal.shapeMorph {
                // Left by Keep Mix part-way through a morph (step 12b). The tiles above edit the
                // first shape; choosing another Shape (or Reset) ends the morph, and so does
                // scrubbing Morph to either end.
                ScrubFieldRow {
                    ScrubField(label: "Morph %", value: morphPercent, travel: SliderTravel(range: 0...100),
                               help: "How far the base shape has melted into a second one, left by Keep Mix. 0 ends the morph and keeps the first shape; 100 ends it and keeps the second.",
                               format: .number.precision(.fractionLength(0...1)),
                               onDrag: drag("Change Morph"))
                    Text("towards \(morph.shape.kind.name)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .marked("fractal.shapeMorph")
            }
        }
    }

    /// The morph's amount as a percentage. At 0 the morph ends on the first shape, at 100 on
    /// the second (`Fractal.clamped()` keeps a morph only strictly between its ends).
    private var morphPercent: Binding<Double> {
        Binding(get: { (state.scene.fractal.shapeMorph?.amount ?? 0) * 100 },
                set: { newValue in
                    state.change(\.fractal, actionName: "Change Morph") {
                        $0.shapeMorph?.amount = (newValue / 100).clamped(to: 0...1)
                        $0 = $0.clamped()
                    }
                })
    }

    /// The shape kind. Choosing another one ends a morph: you've picked a shape. (A picker doesn't
    /// report choosing the kind already shown, so that leaves the morph; Reset ends it too.)
    var shapeKind: Binding<BaseShape.Kind> {
        Binding(get: { state.scene.fractal.shape.kind },
                set: { newValue in
                    state.change(\.fractal, actionName: "Change Base Shape") {
                        $0.shape.kind = newValue
                        $0.shapeMorph = nil
                    }
                })
    }
}
