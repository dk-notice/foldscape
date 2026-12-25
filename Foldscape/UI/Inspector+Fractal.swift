import SwiftUI

/// The Shape tab's Fractal section: how many times the folds repeat, how much each repeat
/// shrinks, and the point it shrinks about.
extension Inspector {
    var fractalSection: some View {
        InspectorSection(title: "Fractal", isExpanded: $showsFractal,
                         reset: { resetFractal(.fractal, actionName: "Reset Fractal") },
                         status: InspectorStatus.fractal(state.scene.fractal),
                         marks: ["fractal.iterations", "fractal.scale", "fractal.centre", "fractal.foldSmoothness"]) {
            // Two rows of three number tiles (step 68b, the first section laid out this way).
            ScrubFieldRow {
                ScrubField(label: "Iterations", value: iterationsNumber,
                           travel: SliderTravel(range: Double(Fractal.iterationRange.lowerBound)...Double(Fractal.iterationRange.upperBound),
                                                step: 1),
                           help: "How many levels of ever smaller copies make up the fractal. More adds finer detail and takes longer to draw; 2 or 3 shows the base shape.",
                           defaultValue: Double(Self.defaultScene.fractal.iterations),
                           onReset: { state.set(\.fractal.iterations, to: Self.defaultScene.fractal.iterations, actionName: "Reset Iterations") },
                           onDrag: drag("Change Iterations"))
                    .marked("fractal.iterations")
                scrubField("Scale", \.fractal.scale, range: Fractal.scaleRange, bar: SliderTravel(range: Fractal.scaleRange),
                           help: "How much smaller each copy is than the one before. About 2 to 3 gives an airy fractal, lower fills it in towards a solid, 1 doesn't shrink at all.")
                    .marked("fractal.scale")
                scrubField("Smoothness", \.fractal.foldSmoothness, range: Fractal.foldSmoothnessRange, bar: .foldSmoothness,
                           help: "Rounds the sharp creases where the mirrors meet into soft, organic curves. 0 keeps crisp edges; higher values melt the shape like coral or eroded stone.")
                    .marked("fractal.foldSmoothness")
            }
            ScrubFieldRow {
                centreField("Center X", \.x, mark: "fractal.centre", index: 0)
                centreField("Center Y", \.y, mark: "fractal.centre", index: 1)
                centreField("Center Z", \.z, mark: "fractal.centre", index: 2)
            }
            // Scaling by 1 about any point changes nothing.
            .disabled(state.scene.fractal.scale == 1)
        }
    }

    /// One axis of the center. Option-click puts back what the section's Reset does: the
    /// Vertex form of the symmetry the planes have (`Fractal.defaultCentre`).
    /// `mark` is the vector's `SettingName` path; the tile is marked by its own axis
    /// (`marked(axis:of:)`), as `xyzRows` marks its rows.
    private func centreField(_ label: String, _ axis: WritableKeyPath<SIMD3<Double>, Double>,
                             mark: String, index: Int) -> some View {
        let centre: WritableKeyPath<SceneModel, SIMD3<Double>> = \.fractal.centre
        return scrubField(label, centre.appending(path: axis), range: Fractal.centreRange,
                   bar: SliderTravel(range: Fractal.centreRange),
                   defaultValue: state.scene.fractal.defaultCentre[keyPath: axis],
                   help: "The point every copy shrinks towards. Moving it makes the shape uneven and can change it completely. Does nothing at Scale 1.")
            .marked(axis: index, of: mark)
    }

    /// Iterations as the tile's number: a whole number, whether dragged or typed.
    private var iterationsNumber: Binding<Double> {
        let iterations = sceneValue(\.fractal.iterations, actionName: "Change Iterations") {
            $0.clamped(to: Fractal.iterationRange)
        }
        return Binding(get: { Double(iterations.wrappedValue) },
                       // Clamped before the conversion: a huge typed number must not overflow Int.
                       set: { iterations.wrappedValue = Int($0.rounded().clamped(to: -1000...1000)) })
    }
}
