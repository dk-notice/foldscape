import SwiftUI

/// Where the finished fractal stands in the world (step 23c): position, turn about its middle,
/// size. Unlike the Fractal section's Center and the transforms, these move the shape as a whole
/// without changing it. The toolbar's Move: Fractal does the same with a drag in the picture.
extension Inspector {
    var placementSection: some View {
        InspectorSection(title: "Placement", isExpanded: $showsPlacement,
                         reset: { state.set(\.placement, to: Placement(), actionName: "Reset Placement") },
                         status: InspectorStatus.placement(state.scene.placement),
                         marks: ["placement"]) {
            xyzRows("Position", \.placement.position, range: Placement.positionRange,
                    slider: SliderTravel.position.range, actionName: "Change Position", mark: "placement.position",
                    help: "Moves the whole fractal through the scene without changing its shape; y is up and down. With Move set to Fractal, Shift-drag in the picture does the same.")
            xyzRows("Turn about", \.placement.rotation, range: Placement.rotationRange,
                    slider: Placement.rotationRange, unit: "°", actionName: "Change Turn", mark: "placement.rotation",
                    help: "Turns the whole fractal about its middle without changing its shape. y spins it like a turntable; x and z tip it over. A drag with Move set to Fractal turns it too.")
            numberRow("Size", \.placement.size, range: Placement.sizeRange, slider: Placement.sizeRange,
                      scale: .logarithmic, actionName: "Change Fractal Size",
                      help: "Makes the whole fractal bigger or smaller in the scene without changing its shape. Unlike moving the camera closer, it changes its size next to the ground.")
                .marked("placement.size")
        }
    }
}
