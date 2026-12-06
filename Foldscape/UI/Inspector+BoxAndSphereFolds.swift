import SwiftUI

/// The box fold and the sphere fold (step 47a): two optional folds after the mirror planes in
/// every iteration, the Mandelbox's own two. Each is a checkbox; its numbers show only while it's on.
extension Inspector {
    var boxAndSphereFoldsSection: some View {
        let fractal = state.scene.fractal
        return InspectorSection(title: "Box and Sphere Folds", isExpanded: $showsBoxAndSphereFolds, reset: {
            resetFractal(.boxAndSphereFolds, actionName: "Reset Box and Sphere Folds")
        }, marks: ["fractal.boxFold", "fractal.boxFoldLimit", "fractal.sphereFold",
                   "fractal.sphereInnerRadius", "fractal.sphereOuterRadius"]) {
            toggleRow("Box fold", isOn: fractal.boxFold,
                      help: "Folds each copy back where it pokes out of a cube, as if the cube's faces were mirrors. Gives boxy panels and terraces.") {
                state.set(\.fractal.boxFold, to: $0, actionName: $0 ? "Turn On Box Fold" : "Turn Off Box Fold")
            }
            .marked("fractal.boxFold")
            if fractal.boxFold {
                numberRow("Fold limit", \.fractal.boxFoldLimit, range: Fractal.boxFoldLimitRange, bar: .boxFoldLimit,
                          actionName: "Change Box Fold Limit",
                          help: "Half the width of the mirrored cube. Small values fold nearly everything into tight panels; large ones leave the shape almost as it was.")
                    .marked("fractal.boxFoldLimit")
            }
            toggleRow("Sphere fold", isOn: fractal.sphereFold,
                      help: "Turns space inside out within a ball, so every copy comes out rounder and full of hollows. With Box fold on, this makes Mandelbox-like shapes.") {
                state.set(\.fractal.sphereFold, to: $0, actionName: $0 ? "Turn On Sphere Fold" : "Turn Off Sphere Fold")
            }
            .marked("fractal.sphereFold")
            if fractal.sphereFold {
                numberRow("Outer radius", value: sphereRadius(\.sphereOuterRadius, actionName: "Change Sphere Outer Radius"),
                          bar: .sphereRadius, actionName: "Change Sphere Outer Radius",
                          help: "How big the ball is that turns inside out. Bigger rounds off more of the shape. 0: no effect.")
                    .marked("fractal.sphereOuterRadius")
                numberRow("Inner radius", value: sphereRadius(\.sphereInnerRadius, actionName: "Change Sphere Inner Radius"),
                          bar: .sphereRadius, actionName: "Change Sphere Inner Radius",
                          help: "Inside this the ball stops turning inside out and only enlarges, which fills in the hollows' middles. Never more than Outer radius.")
                    .marked("fractal.sphereInnerRadius")
            }
        }
    }

    /// One of the sphere fold's radii. The inner radius stays no bigger than the outer one: raising
    /// the inner past it stops there, and lowering the outer below it takes the inner down too.
    private func sphereRadius(_ radius: WritableKeyPath<Fractal, Double>, actionName: String) -> Binding<Double> {
        Binding(get: { state.scene.fractal[keyPath: radius] },
                set: { newValue in
                    var fractal = state.scene.fractal
                    fractal[keyPath: radius] = newValue.clamped(to: Fractal.sphereRadiusRange)
                    fractal.sphereInnerRadius = min(fractal.sphereInnerRadius, fractal.sphereOuterRadius)
                    state.set(\.fractal, to: fractal, actionName: actionName)
                })
    }
}
