import SwiftUI

/// Where the finished fractal stands in the world (step 23c): position, rotation about its
/// middle, size. Unlike the Fractal section's Center and the transforms, these move the shape as
/// a whole without changing it. The toolbar's Move: Fractal does the same with a drag in the
/// picture. Three rows of number tiles (step 69c; UI-026 of the inspector review).
extension Inspector {
    var placementSection: some View {
        InspectorSection(title: "Placement", isExpanded: $showsPlacement,
                         reset: { state.set(\.placement, to: Placement(), actionName: "Reset Placement") },
                         status: InspectorStatus.placement(state.scene.placement),
                         marks: ["placement"]) {
            // Position has no natural range (how far is far depends on the scene), so its
            // tiles have no bar and scrub by a fixed amount a point: the first of that kind.
            xyzTiles("Position", \.placement.position, range: Placement.positionRange, bar: .position,
                     showsBar: false, scrubPerPoint: Self.positionPerPoint, nudgeAmount: Self.positionNudge,
                     actionName: "Change Position", mark: "placement.position",
                     help: "Moves the whole fractal through the scene without changing its shape; Y is up and down. With Move set to Fractal, Shift-drag in the picture does the same.")
            xyzTiles("Rotation", \.placement.rotation, range: Placement.rotationRange,
                     bar: SliderTravel(range: Placement.rotationRange), unit: "°",
                     actionName: "Change Rotation", mark: "placement.rotation",
                     help: "Turns the whole fractal about its middle without changing its shape. Y spins it like a turntable; X and Z tip it over. A drag with Move set to Fractal turns it too.")
            // Logarithmic: from 0.5× to 1× is as long a scrub as from 1× to 2×.
            ScrubFieldRow(marks: ["placement.size"]) {
                scrubField("Size", \.placement.size, range: Placement.sizeRange,
                           bar: SliderTravel(range: Placement.sizeRange, scale: .logarithmic), unit: "×",
                           actionName: "Change Fractal Size",
                           help: "Makes the whole fractal bigger or smaller in the scene without changing its shape: 2× is twice as big. Unlike moving the camera closer, it changes its size next to the ground.")
                    .marked("placement.size")
            }
        }
    }

    /// Position's speeds, as Blender's Location field has (0.01 a pixel); an arrow key five
    /// times that, as Center's is. First guesses, to be tuned by hand.
    static let positionPerPoint = 0.01, positionNudge = 0.05
}
