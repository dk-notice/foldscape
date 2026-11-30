import SwiftUI

/// A pre- or post-transform: rotation about x, y, z (applied z first, then y, then x) and a
/// shift; the pre-transform also has the rotation step (iteration i turns by rotation + i × step). The rotation sliders cover the small twists that give useful shapes, and the boxes
/// take any angle. The shift slider covers the full ±2 (the megastructure's shifts are about ±1.9).
extension Inspector {
    func transformSection(_ title: String, _ transform: WritableKeyPath<Fractal, FractalTransform>,
                          isExpanded: Binding<Bool>) -> some View {
        Section(isExpanded: isExpanded) {
            ForEach(0..<3, id: \.self) { axis in
                fractalRow("Rotation about \(Self.axisNames[axis])",
                           transform.appending(path: Self.axis(axis, of: \.rotation)),
                           FractalTransform.rotationRange, slider: -45...45, unit: "°",
                           actionName: "Change \(title) Rotation")
            }
            // Distinct ids from the rotation rows (3–5, not 0–2): two ForEach in one section
            // with the same ids made SwiftUI show the rotation rows twice.
            ForEach(3..<6, id: \.self) { row in
                let axis = row - 3
                fractalRow("Shift \(Self.axisNames[axis])",
                           transform.appending(path: Self.axis(axis, of: \.translation)),
                           FractalTransform.translationRange, slider: FractalTransform.translationRange,
                           actionName: "Change \(title) Shift")
            }
            if transform == \Fractal.preTransform {
                // Ids 6–8, again distinct from the rows above.
                ForEach(6..<9, id: \.self) { row in
                    let axis = row - 6
                    fractalRow("Rotation step \(Self.axisNames[axis])", Self.stepAxis(axis),
                               Fractal.rotationStepRange, slider: -45...45, unit: "°",
                               actionName: "Change Rotation Step")
                }
                .help("Each iteration turns this much further than the one before")
            }
        } header: {
            header(title) {
                var fractal = state.scene.fractal
                fractal[keyPath: transform] = Fractal()[keyPath: transform]
                if transform == \Fractal.preTransform { fractal.rotationStep = Fractal().rotationStep }
                state.setFractal(fractal, actionName: "Reset \(title)")
            }
        }
    }

    static let axisNames = ["x", "y", "z"]

    private static func stepAxis(_ axis: Int) -> WritableKeyPath<Fractal, Double> {
        let axes: [WritableKeyPath<Fractal, Double>] = [\.rotationStep.x, \.rotationStep.y, \.rotationStep.z]
        return axes[axis]
    }

    static func betweenFoldsAxis(_ axis: Int) -> WritableKeyPath<Fractal, Double> {
        let axes: [WritableKeyPath<Fractal, Double>] = [\.shiftBetweenFolds.x, \.shiftBetweenFolds.y,
                                                        \.shiftBetweenFolds.z]
        return axes[axis]
    }

    private static func axis(_ axis: Int, of vector: WritableKeyPath<FractalTransform, SIMD3<Double>>)
        -> WritableKeyPath<FractalTransform, Double> {
        [vector.appending(path: \.x), vector.appending(path: \.y), vector.appending(path: \.z)][axis]
    }
}
