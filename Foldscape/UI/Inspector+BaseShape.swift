import SwiftUI

/// The base shape the fold stack is carved from: its kind, size, thickness (cylinder, ring,
/// slab only), rounding (called Bevel for the bevelled box; none for the ring) and the
/// cylinder cut. Rows a shape doesn't use are hidden, so the section stays short.
extension Inspector {
    var baseShapeSection: some View {
        let shape = state.scene.fractal.shape
        return InspectorSection(title: "Base Shape", isExpanded: $showsBaseShape, reset: {
            var fractal = state.scene.fractal
            fractal.shape = BaseShape()
            fractal.shapeMorph = nil
            state.setFractal(fractal, actionName: "Reset Base Shape")
        }) {
            if let morph = state.scene.fractal.shapeMorph {
                // Left by Keep Mix part-way through a morph (step 12b). The rows below edit the
                // first shape; choosing another Shape (or Reset) ends the morph.
                LabeledContent("") {
                    Text("Morphing \(Int((morph.amount * 100).rounded())) % towards \(morphTarget(morph.shape, from: shape))")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            LabeledContent("Shape") {
                Picker("Shape", selection: shapeKind) {
                    ForEach(BaseShape.Kind.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            fractalRow("Size", \.shape.size, BaseShape.sizeRange, slider: BaseShape.sizeRange)
            if shape.kind.usesThickness {
                fractalRow(shape.kind == .ring ? "Tube" : "Thickness", \.shape.thickness,
                           BaseShape.thicknessRange, slider: 0.01...1, actionName: "Change Thickness")
            }
            if shape.kind.usesRounding {
                fractalRow(shape.kind == .bevelledBox ? "Bevel" : "Rounding", \.shape.rounding,
                           BaseShape.roundingRange, slider: 0...0.5, actionName: "Change Rounding")
            }
            fractalRow("Cut radius", \.shape.cutRadius, BaseShape.cutRadiusRange, slider: 0...1)
            if shape.cutRadius > 0 {
                LabeledContent("Cut along") {
                    Picker("Cut along", selection: shapeValue(\.cutAxis, actionName: "Change Cut Direction")) {
                        ForEach(BaseShape.Axis.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                }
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
                    state.setFractal(fractal, actionName: "Change Base Shape")
                })
    }

    /// A non-number base shape setting, written through `setFractal` so it can be undone.
    private func shapeValue<Value>(_ keyPath: WritableKeyPath<BaseShape, Value>,
                                   actionName: String) -> Binding<Value> {
        Binding(get: { state.scene.fractal.shape[keyPath: keyPath] },
                set: { newValue in
                    var fractal = state.scene.fractal
                    fractal.shape[keyPath: keyPath] = newValue
                    state.setFractal(fractal, actionName: actionName)
                })
    }
}
