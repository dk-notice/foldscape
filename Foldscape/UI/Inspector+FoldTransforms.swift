import SwiftUI

/// The Transform tab's Fold Transforms section (step 69b-1; Pre-transform, Post-transform and Fold
/// Planes' Mid-fold rows before): the turns and shifts applied to every copy around its
/// folding, each one row of X, Y and Z tiles. In the order they matter most, not the order
/// they run in (UI-020 of the inspector review): After (after the mirrors, before the copy
/// shrinks), Rotation Step (iteration i turns by Before's rotation + i × step), Between
/// (Mid-fold: between two runs through the mirrors) and Before, which no gallery scene used.
///
/// A rotation is about x, y and z, applied z first, then y, then x. Its tiles scrub over the
/// small twists that give useful shapes and take any angle typed; a shift's cover the full ±2
/// (the megastructure's shifts are under 2) at Center's speed, since both move the copies.
extension Inspector {
    var foldTransformsSection: some View {
        let fractal = state.scene.fractal
        return InspectorSection(title: "Fold Transforms", isExpanded: $showsFoldTransforms, reset: {
            resetFractal(.foldTransforms, actionName: "Reset Fold Transforms")
        }, status: InspectorStatus.foldTransforms(fractal),
                                marks: ["fractal.postTransform", "fractal.rotationStep", "fractal.foldsTwice",
                                        "fractal.midFoldSplit", "fractal.rotateBetweenFolds",
                                        "fractal.shiftBetweenFolds", "fractal.preTransform"]) {
            groupHeading("After", marks: ["fractal.postTransform"])
            groupRows(marks: ["fractal.postTransform"]) {
                xyzTiles("Rotation", \.fractal.postTransform.rotation,
                         range: FractalTransform.rotationRange, bar: Self.rotationBar, unit: "°",
                         actionName: "Change Rotation After Folds", mark: "fractal.postTransform.rotation",
                         help: "Turns every copy after it's mirrored, before it shrinks. A few degrees bends the whole fractal; more scrambles it.")
                xyzTiles("Shift", \.fractal.postTransform.translation,
                         range: FractalTransform.translationRange, bar: Self.shiftBar,
                         scrubPerPoint: Self.centrePerPoint, nudgeAmount: Self.centreNudge,
                         actionName: "Change Shift After Folds", mark: "fractal.postTransform.translation",
                         help: "Moves every copy after it's mirrored, before it shrinks. Even a small shift can change the shape completely.")
            }
            // The groups share their tiles' names, so the control channel names them by group.
            .environment(\.controlSection, "Fold Transforms/After")

            groupHeading("Rotation Step", marks: ["fractal.rotationStep"])
            xyzTiles("Step", \.fractal.rotationStep,
                     range: Fractal.rotationStepRange, bar: Self.rotationBar, unit: "°",
                     actionName: "Change Rotation Step", mark: "fractal.rotationStep",
                     help: "Turns each smaller copy this much further than the one before, so the finer detail twists more and more.")

            betweenRows

            groupHeading("Before", marks: ["fractal.preTransform"])
            groupRows(marks: ["fractal.preTransform"]) {
                xyzTiles("Rotation", \.fractal.preTransform.rotation,
                         range: FractalTransform.rotationRange, bar: Self.rotationBar, unit: "°",
                         actionName: "Change Rotation Before Folds", mark: "fractal.preTransform.rotation",
                         help: "Turns every copy before it's mirrored. A few degrees bends the whole fractal; more scrambles it.")
                xyzTiles("Shift", \.fractal.preTransform.translation,
                         range: FractalTransform.translationRange, bar: Self.shiftBar,
                         scrubPerPoint: Self.centrePerPoint, nudgeAmount: Self.centreNudge,
                         actionName: "Change Shift Before Folds", mark: "fractal.preTransform.translation",
                         help: "Moves every copy before it's mirrored. Even a small shift can change the shape completely.")
            }
            .environment(\.controlSection, "Fold Transforms/Before")
        }
    }

    /// The small twists that give useful shapes; the box takes any angle. Rotation Step's was
    /// widened from ±30° because Megastructure's −40.7° sat pinned at the end (step 11b).
    private static let rotationBar = SliderTravel(range: -45...45)
    private static let shiftBar = SliderTravel(range: FractalTransform.translationRange)

    private enum MidFoldMode: Hashable {
        case off, repeatAll, splitPlanes

        var name: String {
            switch self {
            case .off: "Off"
            case .repeatAll: "Repeat all"
            case .splitPlanes: "Split planes"
            }
        }
    }

    private var midFoldMode: MidFoldMode {
        let fractal = state.scene.fractal
        guard fractal.foldsTwice else { return .off }
        return fractal.midFoldSplit > 0 ? .splitPlanes : .repeatAll
    }

    /// Between, the interleaved mid-fold transform (step 59): off, repeating all mirrors after
    /// a rotation and shift (the megastructure's fold twice), or splitting the mirror list in
    /// two with the rotation and shift between the halves. The menu stays in view; its rows
    /// show while it is on and keep their values while it is off.
    @ViewBuilder private var betweenRows: some View {
        let fractal = state.scene.fractal
        groupHeading("Between", marks: ["fractal.foldsTwice", "fractal.midFoldSplit",
                                        "fractal.rotateBetweenFolds", "fractal.shiftBetweenFolds"]) {
            ControlMenu(name: "Mid-fold", title: midFoldMode.name, current: midFoldMode.name, items: [
                .option(ControlOption(title: "Off") { FileMenu.afterEditing { setMidFoldMode(.off) } }),
                .option(ControlOption(title: "Repeat all") { FileMenu.afterEditing { setMidFoldMode(.repeatAll) } }),
                .option(ControlOption(title: "Split planes") { FileMenu.afterEditing { setMidFoldMode(.splitPlanes) } }),
            ])
            .controlSize(.small)
            .fixedSize()
            .marked("fractal.foldsTwice", "fractal.midFoldSplit")
            .environment(\.marksInsideTile, true)
        }
        .help("Mid-fold: a rotation and shift between mirrors. Repeat all runs every mirror twice (megastructures); Split planes divides the mirror list in two.")
        if fractal.foldsTwice || state.filtersInspector {
            if fractal.midFoldSplit > 0 || state.filtersInspector {
                ScrubFieldRow {
                    splitAfterTile
                    if !state.filtersInspector {
                        Text("of \(fractal.planes.count) planes")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        tileGap
                    }
                }
                .marked("fractal.midFoldSplit")
            }
            groupRows(marks: ["fractal.rotateBetweenFolds", "fractal.shiftBetweenFolds"]) {
                xyzTiles("Rotation", \.fractal.rotateBetweenFolds,
                         range: FractalTransform.rotationRange, bar: .midFoldRotation, unit: "°",
                         actionName: "Change Rotation Between Folds", mark: "fractal.rotateBetweenFolds",
                         help: "Turns each copy between its two mirror groups. Even a small twist turns cubic lattices into ribbed vaults and pleated shells.")
                xyzTiles("Shift", \.fractal.shiftBetweenFolds,
                         range: FractalTransform.translationRange, bar: Self.shiftBar,
                         scrubPerPoint: Self.centrePerPoint, nudgeAmount: Self.centreNudge,
                         actionName: "Change Shift Between Folds", mark: "fractal.shiftBetweenFolds",
                         help: "Moves each copy between its two mirror groups. Small changes rearrange the whole structure.")
            }
            .environment(\.controlSection, "Fold Transforms/Between")
        }
    }

    /// Which plane the list is split after. With "only animated" on it shows for Repeat all
    /// too, as 0, so a clip that keys it across the two modes can still be read.
    private var splitAfterTile: ScrubField {
        let fractal = state.scene.fractal
        let lower = state.filtersInspector ? 0 : 1
        let upper = max(fractal.planes.count - 1, 1)
        let split = fractal.midFoldSplit.clamped(to: lower...upper)
        return ScrubField(label: "Split After",
                          value: Binding(get: { Double(split) }, set: { newValue in
                              state.change(\.fractal, actionName: "Change Mid-Fold Split") {
                                  // Clamped before the conversion: a huge typed number must not overflow Int.
                                  $0.midFoldSplit = Int(newValue.rounded().clamped(to: -1000...1000))
                                      .clamped(to: lower...max($0.planes.count - 1, 1))
                              }
                          }),
                          travel: SliderTravel(range: Double(lower)...Double(upper), step: 1),
                          help: "Runs planes 1 through this number, applies Between's rotation and shift, then runs the remaining mirrors.",
                          onDrag: drag("Change Mid-Fold Split"),
                          valueName: split == 0 ? "Repeat all" : nil)
    }

    private func setMidFoldMode(_ mode: MidFoldMode) {
        switch mode {
        case .off:
            state.change(\.fractal, actionName: "Turn Off Mid-Fold") { $0.foldsTwice = false }
        case .repeatAll:
            state.change(\.fractal, actionName: "Repeat All Folds") {
                $0.foldsTwice = true
                $0.midFoldSplit = 0
            }
        case .splitPlanes:
            state.change(\.fractal, actionName: "Split Fold Planes") {
                $0.foldsTwice = true
                let upper = max($0.planes.count - 1, 1)
                if $0.midFoldSplit <= 0 || $0.midFoldSplit > upper {
                    $0.midFoldSplit = max(1, min($0.planes.count / 2, upper))
                }
            }
        }
    }
}
