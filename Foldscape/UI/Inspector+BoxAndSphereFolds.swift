import SwiftUI

/// The box fold and the sphere fold (step 47a): two optional folds after the mirror planes in
/// every iteration, the Mandelbox's own two. Each is a checkbox; its numbers show only while it's on.
extension Inspector {
    var boxAndSphereFoldsSection: some View {
        let fractal = state.scene.fractal
        let anyOn = fractal.boxFold || fractal.sphereFold
        return InspectorSection(
            title: "Box & Sphere",
            isExpanded: $showsBoxAndSphereFolds,
            reset: { resetFractal(.boxAndSphereFolds, actionName: "Reset Box & Sphere") },
            status: InspectorStatus.boxAndSphereFolds(fractal),
            enable: SectionSwitch(
                isOn: anyOn,
                help: "Turns both Box and Sphere folds on or off together for rounded, porous Mandelbox-like shapes. Open the section to toggle each fold separately."
            ) { on in
                var updated = state.scene.fractal
                updated.boxFold = on
                updated.sphereFold = on
                state.set(\.fractal, to: updated, actionName: on ? "Enable Box & Sphere Folds" : "Disable Box & Sphere Folds")
            },
            marks: ["fractal.boxFold", "fractal.boxFoldLimit", "fractal.sphereFold",
                    "fractal.sphereInnerRadius", "fractal.sphereOuterRadius"]
        ) {
            toggleRow("Box fold", isOn: fractal.boxFold,
                      help: "Folds each copy back where it pokes out of a cube, as if the cube's faces were mirrors. Best with Sphere fold on too: together they make rounded, porous, Mandelbox-like shapes. On its own it often swells the shape into a solid block.") {
                state.set(\.fractal.boxFold, to: $0, actionName: $0 ? "Turn On Box Fold" : "Turn Off Box Fold")
            }
            .marked("fractal.boxFold")
            let showsBoxLimit = fractal.boxFold || (fractal.schedule.isEnabled && fractal.schedule.boxFold)
                || state.filtersInspector
            if showsBoxLimit {
                numberRow("Fold limit", \.fractal.boxFoldLimit, range: Fractal.boxFoldLimitRange, bar: .boxFoldLimit,
                          actionName: "Change Box Fold Limit",
                          help: "Half the width of the mirrored cube. Lower values shrink the shape into scattered clusters; higher ones swell it into a big, lumpy mass.")
                    .marked("fractal.boxFoldLimit")
            }
            toggleRow("Sphere fold", isOn: fractal.sphereFold,
                      help: "Turns space inside out within a ball, so copies come out rounder and full of hollows. On its own it changes most shapes little; with Box fold on too it makes rounded, porous, Mandelbox-like shapes.") {
                state.set(\.fractal.sphereFold, to: $0, actionName: $0 ? "Turn On Sphere Fold" : "Turn Off Sphere Fold")
            }
            .marked("fractal.sphereFold")
            let showsSphereRadii = fractal.sphereFold || (fractal.schedule.isEnabled && fractal.schedule.sphereFold)
                || state.filtersInspector
            if showsSphereRadii {
                numberRow("Outer radius", value: sphereRadius(\.sphereOuterRadius, actionName: "Change Sphere Outer Radius"),
                          bar: .sphereOuterRadius, actionName: "Change Sphere Outer Radius",
                          defaultValue: Self.defaultScene.fractal.sphereOuterRadius,
                          onReset: { resetSphereRadius(\.sphereOuterRadius, to: Self.defaultScene.fractal.sphereOuterRadius, actionName: "Reset Sphere Outer Radius") },
                          help: "How big the ball is that turns inside out. Around 1 gives the bubbly look; bigger can break the shape into scattered pieces. 0: no effect.")
                    .marked("fractal.sphereOuterRadius")
                numberRow("Inner radius", value: sphereRadius(\.sphereInnerRadius, actionName: "Change Sphere Inner Radius"),
                          bar: .sphereInnerRadius, actionName: "Change Sphere Inner Radius",
                          defaultValue: Self.defaultScene.fractal.sphereInnerRadius,
                          onReset: { resetSphereRadius(\.sphereInnerRadius, to: Self.defaultScene.fractal.sphereInnerRadius, actionName: "Reset Sphere Inner Radius") },
                          help: "Inside this the ball stops turning inside out and only enlarges evenly. Lower gives finer, busier bubbles; at Outer radius the sphere fold does nothing. Never more than Outer radius.")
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

    private func resetSphereRadius(_ radius: WritableKeyPath<Fractal, Double>, to defaultValue: Double, actionName: String) {
        var fractal = state.scene.fractal
        fractal[keyPath: radius] = defaultValue
        fractal.sphereInnerRadius = min(fractal.sphereInnerRadius, fractal.sphereOuterRadius)
        state.set(\.fractal, to: fractal, actionName: actionName)
    }
}
