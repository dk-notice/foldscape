import SwiftUI

/// The base shape the fold stack is carved from: its kind, size, thickness (cylinder, ring,
/// slab only), rounding (called Bevel for the bevelled box; none for the ring) and the
/// cylinder cut. Rows a shape doesn't use are hidden, so the section stays short.
extension Inspector {
    var baseShapeSection: some View {
        let shape = state.scene.fractal.shape
        return InspectorSection(title: "Base Shape", isExpanded: $showsBaseShape, reset: {
            resetFractal(.baseShape, actionName: "Reset Base Shape")
        }, status: InspectorStatus.baseShape(state.scene.fractal), marks: ["fractal.shape", "fractal.shapeMorph"]) {
            if let morph = state.scene.fractal.shapeMorph {
                // Left by Keep Mix part-way through a morph (step 12b). The rows below edit the
                // first shape; choosing another Shape (or Reset) ends the morph.
                note("Morphing \(Int((morph.amount * 100).rounded())) % towards \(morphTarget(morph.shape, from: shape))")
                    .marked("fractal.shapeMorph")
            }
            row("Shape", help: "The small solid every copy of the fractal is made of. At high Iterations it's too small to see: set Iterations to 2 to watch it.") {
                Picker("Shape", selection: shapeKind) {
                    ForEach(BaseShape.Kind.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            .marked("fractal.shape.kind")
            numberRow("Size", \.fractal.shape.size, range: BaseShape.sizeRange, slider: BaseShape.sizeRange,
                      help: "How big the base solid is. Bigger copies overlap and merge into a heavier shape; smaller ones leave more gaps.")
                .marked("fractal.shape.size")
            if shape.kind.usesThickness || state.filtersInspector {
                numberRow(shape.kind == .ring ? "Tube" : "Thickness", \.fractal.shape.thickness,
                          range: BaseShape.thicknessRange, slider: 0.01...1, actionName: "Change Thickness",
                          help: shape.kind == .ring ? "How fat the ring is: a thin wire at the low end, a chunky doughnut at the high end." : shape.kind == .cylinder ? "How tall the cylinder is." : "How thick the slab is, top to bottom.")
                    .marked("fractal.shape.thickness")
            }
            if shape.kind.usesRounding || state.filtersInspector {
                numberRow(shape.kind == .bevelledBox ? "Bevel" : "Rounding", \.fractal.shape.rounding,
                          range: BaseShape.roundingRange, slider: 0...0.5, actionName: "Change Rounding",
                          help: shape.kind == .bevelledBox ? "Cuts the box's edges off flat, wider as it grows. 0 keeps them sharp." : "Rounds off the base solid's edges, more as it grows. 0 keeps them sharp.")
                    .marked("fractal.shape.rounding")
            }
            numberRow("Cut radius", \.fractal.shape.cutRadius, range: BaseShape.cutRadiusRange, slider: 0...1,
                      help: "Drills a round hole through every copy of the base solid; bigger is a wider hole. 0: no hole.")
                .marked("fractal.shape.cutRadius")
            if shape.cutRadius > 0 || state.filtersInspector {
                row("Cut along", help: "Which way the hole runs through the base solid.") {
                    Picker("Cut along", selection: sceneValue(\.fractal.shape.cutAxis, actionName: "Change Cut Direction")) {
                        ForEach(BaseShape.Axis.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                }
                .marked("fractal.shape.cutAxis")
            }
        }
    }

    /// "Ring", or for two shapes of one kind (the morph is between cut axes) "Box cut along z".
    private func morphTarget(_ target: BaseShape, from shape: BaseShape) -> String {
        target.kind == shape.kind ? "\(target.kind.name) cut along \(target.cutAxis.rawValue)" : target.kind.name
    }

    /// The shape kind. Choosing another one ends a morph: you've picked a shape. (A picker doesn't
    /// report choosing the kind already shown, so that leaves the morph; Reset ends it too.)
    private var shapeKind: Binding<BaseShape.Kind> {
        Binding(get: { state.scene.fractal.shape.kind },
                set: { newValue in
                    var fractal = state.scene.fractal
                    fractal.shape.kind = newValue
                    fractal.shapeMorph = nil
                    state.set(\.fractal, to: fractal, actionName: "Change Base Shape")
                })
    }
}
