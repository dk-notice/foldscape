import SwiftUI

/// A pre- or post-transform: rotation about x, y, z (applied z first, then y, then x) and a
/// shift; the pre-transform also has the rotation step (iteration i turns by rotation + i × step). The rotation sliders cover the small twists that give useful shapes, and the boxes
/// take any angle. The shift slider covers the full ±2 (the megastructure's shifts are under 2).
extension Inspector {
    func transformSection(_ title: String, _ transform: WritableKeyPath<Fractal, FractalTransform>,
                          isExpanded: Binding<Bool>) -> some View {
        let fractalPath: WritableKeyPath<SceneModel, Fractal> = \.fractal
        let transformPath = fractalPath.appending(path: transform)
        let before = transform == \Fractal.preTransform
        let when = before ? "before it's mirrored" : "after it's mirrored, before it shrinks"
        return InspectorSection(title: title, isExpanded: isExpanded, reset: {
            resetFractal(before ? .preTransform : .postTransform, actionName: "Reset \(title)")
        }, status: before ? InspectorStatus.preTransform(state.scene.fractal) : InspectorStatus.postTransform(state.scene.fractal),
                                marks: before ? ["fractal.preTransform", "fractal.rotationStep"] : ["fractal.postTransform"]) {
            xyzRows("Rotation about", transformPath.appending(path: \.rotation),
                    range: FractalTransform.rotationRange, slider: -45...45, unit: "°",
                    actionName: "Change \(title) Rotation",
                    mark: before ? "fractal.preTransform.rotation" : "fractal.postTransform.rotation",
                    help: "Turns every copy \(when). A few degrees bends the whole fractal; more scrambles it.")
            xyzRows("Shift", transformPath.appending(path: \.translation),
                    range: FractalTransform.translationRange, slider: FractalTransform.translationRange,
                    actionName: "Change \(title) Shift",
                    mark: before ? "fractal.preTransform.translation" : "fractal.postTransform.translation",
                    help: "Moves every copy \(when). Even a small shift can change the shape completely.")
            if before {
                xyzRows("Rotation step", \.fractal.rotationStep,
                        range: Fractal.rotationStepRange, slider: -45...45, unit: "°",
                        actionName: "Change Rotation Step", mark: "fractal.rotationStep",
                        help: "Turns each smaller copy this much further than the one before, so the finer detail twists more and more.")
            }
        }
    }
}
