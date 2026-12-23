import SwiftUI

/// Per-iteration hybrid fold & scale schedule (step 59): early macro iterations set the silhouette
/// using the main fractal settings, and deeper iterations from `Switch at` onward switch to a
/// second detail recipe for fine surface filigree.
extension Inspector {
    var hybridScheduleSection: some View {
        let schedule = state.scene.fractal.schedule
        return InspectorSection(
            title: "Hybrid Schedule",
            isExpanded: $showsSchedule,
            reset: { resetFractal(.schedule, actionName: "Reset Hybrid Schedule") },
            status: InspectorStatus.schedule(schedule),
            enable: SectionSwitch(
                isOn: schedule.isEnabled,
                help: "Runs the main fractal recipe for early macro iterations and switches to a second detail recipe for fine surface filigree.",
                mark: "fractal.schedule.isEnabled"
            ) { on in
                state.set(\.fractal.schedule.isEnabled, to: on,
                          actionName: on ? "Enable Hybrid Schedule" : "Disable Hybrid Schedule")
            },
            marks: ["fractal.schedule"]
        ) {
            if schedule.isEnabled || state.filtersInspector {
                row("Switch at", help: "Iteration where the detail recipe begins. Lower values apply detail to big features; higher values keep the macro silhouette and carve only fine filigree.") {
                    ControlStepper("Switch at", value: sceneValue(\.fractal.schedule.startIteration, actionName: "Change Switch Iteration") {
                        $0.clamped(to: IterationSchedule.startIterationRange)
                    }, in: IterationSchedule.startIterationRange) {
                        Text("Iter \(schedule.startIteration)").monospacedDigit()
                    }
                    .accessibilityLabel("Switch at iteration")
                }
                .marked("fractal.schedule.startIteration")
                row("Detail fold", help: "Mirror symmetry used for the detail iterations. Pick a different symmetry from the main shape to carve fine lattice or crystal filigree over a bold silhouette.") {
                    ControlMenu(name: "Detail fold", title: schedule.fold.name, current: schedule.fold.name,
                                items: IterationSchedule.Fold.allCases.map { fold in
                        .option(ControlOption(title: fold.name) {
                            FileMenu.afterEditing { state.set(\.fractal.schedule.fold, to: fold, actionName: "Change Detail Fold") }
                        })
                    })
                    .fixedSize()
                }
                .marked("fractal.schedule.fold")
                numberRow("Detail scale", \.fractal.schedule.scale, range: Fractal.scaleRange, bar: .scheduleScale,
                          actionName: "Change Detail Scale",
                          help: "How much smaller each detail copy shrinks. Higher values carve delicate lacy filigree; lower ones keep dense carved ridges.")
                    .marked("fractal.schedule.scale")
                xyzRows("Detail center", \.fractal.schedule.centre,
                        range: Fractal.centreRange, slider: Fractal.centreRange,
                        actionName: "Change Detail Center", mark: "fractal.schedule.centre",
                        help: "Where each detail copy shrinks towards. Moving it shifts which polyhedral motif grows on the fine surface; does nothing at Scale 1.")
                    .disabled(schedule.scale == 1)
                toggleRow("Detail Menger", isOn: schedule.mengerFold,
                          help: "Applies the conditional-Z Menger mirror during detail iterations (uses Menger split from Fold Planes).") {
                    state.set(\.fractal.schedule.mengerFold, to: $0,
                              actionName: $0 ? "Turn On Detail Menger Fold" : "Turn Off Detail Menger Fold")
                }
                .marked("fractal.schedule.mengerFold")
                toggleRow("Detail Box", isOn: schedule.boxFold,
                          help: "Applies the box fold during detail iterations (uses Fold limit from Box & Sphere).") {
                    state.set(\.fractal.schedule.boxFold, to: $0,
                              actionName: $0 ? "Turn On Detail Box Fold" : "Turn Off Detail Box Fold")
                }
                .marked("fractal.schedule.boxFold")
                toggleRow("Detail Sphere", isOn: schedule.sphereFold,
                          help: "Applies the sphere fold during detail iterations (uses Outer and Inner radius from Box & Sphere).") {
                    state.set(\.fractal.schedule.sphereFold, to: $0,
                              actionName: $0 ? "Turn On Detail Sphere Fold" : "Turn Off Detail Sphere Fold")
                }
                .marked("fractal.schedule.sphereFold")
            } else {
                note("Turn on above to run one recipe for early macro shape and a second for fine surface detail.")
            }
        }
    }
}
