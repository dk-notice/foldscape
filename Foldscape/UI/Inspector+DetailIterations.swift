import SwiftUI

/// The Fractal tab's Detail Iterations section (step 69b-1; Hybrid Schedule before): the
/// per-iteration fold and scale schedule of step 59. The first iterations set the silhouette
/// with the main fractal's settings, and from `After` on the deeper ones run a second recipe
/// for fine surface filigree: its own mirrors, scale and center, and its own Menger, Box and
/// Sphere switches, whose numbers are the ones Folds has (`Inspector+Folds.swift`).
extension Inspector {
    var detailIterationsSection: some View {
        let fractal = state.scene.fractal
        let schedule = fractal.schedule
        return InspectorSection(
            title: "Detail Iterations",
            isExpanded: $showsSchedule,
            reset: { resetFractal(.schedule, actionName: "Reset Detail Iterations") },
            status: InspectorStatus.schedule(fractal),
            enable: SectionSwitch(
                isOn: schedule.isEnabled,
                help: "Runs the main fractal recipe for the first iterations and a second, detail recipe for the rest: fine surface filigree over a bold silhouette.",
                mark: "fractal.schedule.isEnabled"
            ) { on in
                state.set(\.fractal.schedule.isEnabled, to: on,
                          actionName: on ? "Enable Detail Iterations" : "Disable Detail Iterations")
            },
            marks: ["fractal.schedule"]
        ) {
            if schedule.isEnabled || state.filtersInspector {
                if !state.filtersInspector { detailCount(fractal) }
                ScrubFieldRow(marks: ["fractal.schedule.startIteration", "fractal.schedule.fold", "fractal.schedule.scale"]) {
                    wholeNumberField("After", \.fractal.schedule.startIteration,
                                     range: IterationSchedule.startIterationRange, actionName: "Change Detail After",
                                     help: "How many iterations run the main recipe before the detail recipe takes over. Lower gives detail to the big features; higher keeps the silhouette and carves only fine filigree.")
                        .marked("fractal.schedule.startIteration")
                    menuTile("Mirrors", title: schedule.fold.name, current: schedule.fold.name,
                             help: "The mirrors of the detail iterations. Use Main keeps the main shape's planes, passes and Mid-fold; a symmetry of its own carves fine lattice or crystal filigree over a bold silhouette.",
                             items: IterationSchedule.Fold.allCases.map { fold in
                                 .option(ControlOption(title: fold.name) {
                                     FileMenu.afterEditing { state.set(\.fractal.schedule.fold, to: fold, actionName: "Change Detail Mirrors") }
                                 })
                             })
                        .marked("fractal.schedule.fold")
                    scrubField("Scale", \.fractal.schedule.scale, range: Fractal.scaleRange, bar: .scheduleScale,
                               actionName: "Change Detail Scale",
                               help: "How much smaller each detail copy shrinks. Higher values carve delicate lacy filigree; lower ones keep dense carved ridges.")
                        .marked("fractal.schedule.scale")
                }
                xyzTiles("Center", \.fractal.schedule.centre,
                         range: Fractal.centreRange, bar: SliderTravel(range: Fractal.centreRange),
                         scrubPerPoint: Self.centrePerPoint, nudgeAmount: Self.centreNudge,
                         actionName: "Change Detail Center", mark: "fractal.schedule.centre",
                         help: "Where each detail copy shrinks towards. Moving it shifts which polyhedral motif grows on the fine surface; does nothing at Scale 1.")
                    .disabled(schedule.scale == 1 && dimsInertControls)
                ScrubFieldRow(marks: ["fractal.schedule.mengerFold", "fractal.schedule.boxFold", "fractal.schedule.sphereFold"]) {
                    foldSwitch("Menger", isOn: schedule.mengerFold,
                               help: "Applies the Menger fold during detail iterations, at the Split below. Does nothing at detail Scale 1 or with detail Center Z at 0.") {
                        state.set(\.fractal.schedule.mengerFold, to: $0,
                                  actionName: $0 ? "Turn On Detail Menger Fold" : "Turn Off Detail Menger Fold")
                    }
                    .marked("fractal.schedule.mengerFold")
                    foldSwitch("Box", isOn: schedule.boxFold,
                               help: "Applies the box fold during detail iterations, at the Limit below.") {
                        state.set(\.fractal.schedule.boxFold, to: $0,
                                  actionName: $0 ? "Turn On Detail Box Fold" : "Turn Off Detail Box Fold")
                    }
                    .marked("fractal.schedule.boxFold")
                    foldSwitch("Sphere", isOn: schedule.sphereFold,
                               help: "Applies the sphere fold during detail iterations, at the Outer and Inner radius below.") {
                        state.set(\.fractal.schedule.sphereFold, to: $0,
                                  actionName: $0 ? "Turn On Detail Sphere Fold" : "Turn Off Detail Sphere Fold")
                    }
                    .marked("fractal.schedule.sphereFold")
                }
                detailFoldNumbers(fractal)
            } else {
                tileNote("Turn on above to run one recipe for early macro shape and a second for fine surface detail.")
            }
        }
    }

    /// "3 main · 9 detail": how the iterations divide. `After` is kept when there are too few
    /// iterations to reach it, so the line says what is left for the detail recipe.
    private func detailCount(_ fractal: Fractal) -> some View {
        Text(fractal.iterations < 2
             ? "Needs 2 iterations or more: the first is always main."
             : InspectorStatus.detailCount(fractal))
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The numbers of the detail folds that are on, under their switches: the values Folds stores
    /// (UI-022), with a line naming those the main folds are using too. Kept to at most three
    /// tiles per row (wrapping into two 2-up rows when all three folds are on so numbers stay
    /// readable at 265 pt). Not with "only animated" on: Folds shows what changes in the clip.
    @ViewBuilder private func detailFoldNumbers(_ fractal: Fractal) -> some View {
        let schedule = fractal.schedule
        if schedule.isEnabled, !state.filtersInspector,
           schedule.mengerFold || schedule.boxFold || schedule.sphereFold {
            if schedule.mengerFold && schedule.boxFold && schedule.sphereFold {
                groupRows {
                    ScrubFieldRow {
                        mengerSplitTile
                        boxLimitTile
                    }
                    ScrubFieldRow {
                        sphereOuterTile
                        sphereInnerTile
                    }
                }
            } else {
                ScrubFieldRow {
                    if schedule.mengerFold { mengerSplitTile }
                    if schedule.boxFold { boxLimitTile }
                    if schedule.sphereFold {
                        sphereOuterTile
                        sphereInnerTile
                    }
                }
            }
            let shared = [(schedule.mengerFold && fractal.mengerFold, "Split"),
                          (schedule.boxFold && fractal.boxFold, "Limit"),
                          (schedule.sphereFold && fractal.sphereFold, "Outer and Inner")].filter(\.0).map(\.1)
            if !shared.isEmpty {
                sharedNote("\(shared.joined(separator: ", ")) \(shared == ["Split"] || shared == ["Limit"] ? "is" : "are") shared with Main")
            }
        }
    }
}
