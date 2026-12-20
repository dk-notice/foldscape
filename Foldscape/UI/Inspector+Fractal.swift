import SwiftUI

/// The Shape tab's Fractal section: how many times the folds repeat, how much each repeat
/// shrinks, and the point it shrinks about.
extension Inspector {
    var fractalSection: some View {
        InspectorSection(title: "Fractal", isExpanded: $showsFractal,
                         reset: { resetFractal(.fractal, actionName: "Reset Fractal") },
                         status: InspectorStatus.fractal(state.scene.fractal),
                         marks: ["fractal.iterations", "fractal.scale", "fractal.centre", "fractal.foldSmoothness"]) {
            SliderRow(label: "Iterations", value: iterationsNumber,
                      bar: SliderTravel(range: Double(Fractal.iterationRange.lowerBound)...Double(Fractal.iterationRange.upperBound),
                                        step: 1),
                      help: "How many levels of ever smaller copies make up the fractal. More adds finer detail and takes longer to draw; 2 or 3 shows the base shape.",
                      defaultValue: Double(Self.defaultScene.fractal.iterations),
                      onReset: { state.set(\.fractal.iterations, to: Self.defaultScene.fractal.iterations, actionName: "Reset Iterations") },
                      onDrag: drag("Change Iterations"))
                .marked("fractal.iterations")
            numberRow("Scale", \.fractal.scale, range: Fractal.scaleRange, slider: Fractal.scaleRange,
                      help: "How much smaller each copy is than the one before. About 2 to 3 gives an airy fractal, lower fills it in towards a solid, 1 doesn't shrink at all.")
                .marked("fractal.scale")
            xyzRows("Center", \.fractal.centre, range: Fractal.centreRange, slider: Fractal.centreRange,
                    mark: "fractal.centre",
                    help: "The point every copy shrinks towards. Moving it makes the shape uneven and can change it completely. Does nothing at Scale 1.")
                // Scaling by 1 about any point changes nothing.
                .disabled(state.scene.fractal.scale == 1)
            numberRow("Smoothness", \.fractal.foldSmoothness, range: Fractal.foldSmoothnessRange, bar: .foldSmoothness,
                      help: "Rounds the sharp creases where the mirrors meet into soft, organic curves. 0 keeps crisp edges; higher values melt the shape like coral or eroded stone.")
                .marked("fractal.foldSmoothness")
        }
    }

    /// Iterations as the row's number: a whole number, whether dragged or typed.
    private var iterationsNumber: Binding<Double> {
        let iterations = sceneValue(\.fractal.iterations, actionName: "Change Iterations") {
            $0.clamped(to: Fractal.iterationRange)
        }
        return Binding(get: { Double(iterations.wrappedValue) },
                       // Clamped before the conversion: a huge typed number must not overflow Int.
                       set: { iterations.wrappedValue = Int($0.rounded().clamped(to: -1000...1000)) })
    }
}
