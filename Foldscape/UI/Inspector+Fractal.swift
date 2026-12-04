import SwiftUI

/// The Shape tab's Fractal section: how many times the folds repeat, how much each repeat
/// shrinks, and the point it shrinks about. Its tooltips wait for the shape review (step 37).
extension Inspector {
    var fractalSection: some View {
        InspectorSection(title: "Fractal", isExpanded: $showsFractal,
                         reset: { state.set(\.fractal, to: Fractal(), actionName: "Reset Fractal") }) {
            SliderRow(label: "Iterations", value: iterationsNumber,
                      bar: SliderTravel(range: Double(Fractal.iterationRange.lowerBound)...Double(Fractal.iterationRange.upperBound),
                                        step: 1),
                      help: nil,
                      onDrag: drag("Change Iterations"))
            numberRow("Scale", \.fractal.scale, range: Fractal.scaleRange, slider: Fractal.scaleRange, help: nil)
            xyzRows("Center", \.fractal.centre, range: Fractal.centreRange, slider: Fractal.centreRange, help: nil)
                // Scaling by 1 about any point changes nothing.
                .disabled(state.scene.fractal.scale == 1)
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
