import SwiftUI

/// A pre- or post-transform: rotation about x, y, z (applied z first, then y, then x) and a
/// shift. The rotation sliders cover the small twists that give useful shapes, and the boxes
/// take any angle; likewise the shift slider covers ±1 and the box ±2.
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
                           FractalTransform.translationRange, slider: -1...1,
                           actionName: "Change \(title) Shift")
            }
        } header: {
            header(title) {
                var fractal = state.scene.fractal
                fractal[keyPath: transform] = Fractal()[keyPath: transform]
                state.setFractal(fractal, actionName: "Reset \(title)")
            }
        }
    }

    static let axisNames = ["x", "y", "z"]

    private static func axis(_ axis: Int, of vector: WritableKeyPath<FractalTransform, SIMD3<Double>>)
        -> WritableKeyPath<FractalTransform, Double> {
        [vector.appending(path: \.x), vector.appending(path: \.y), vector.appending(path: \.z)][axis]
    }
}
