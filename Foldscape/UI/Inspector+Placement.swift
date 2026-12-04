import SwiftUI

/// Where the finished fractal stands in the world (step 23c): position, turn about its middle,
/// size. Unlike the Fractal section's Center and the transforms, these move the shape as a whole
/// without changing it. The toolbar's Move: Fractal does the same with a drag in the picture.
extension Inspector {
    var placementSection: some View {
        InspectorSection(title: "Placement", isExpanded: $showsPlacement,
                         reset: { state.set(\.placement, to: Placement(), actionName: "Reset Placement") }) {
            xyzRows("Position", \.placement.position, range: Placement.positionRange,
                    slider: SliderTravel.position.range, actionName: "Change Position", help: nil)
            xyzRows("Turn about", \.placement.rotation, range: Placement.rotationRange,
                    slider: Placement.rotationRange, unit: "°", actionName: "Change Turn", help: nil)
            numberRow("Size", \.placement.size, range: Placement.sizeRange, slider: Placement.sizeRange,
                      scale: .logarithmic, actionName: "Change Fractal Size", help: nil)
        }
        .help("Moves, turns and sizes the whole fractal in the world, without changing its shape")
    }
}
