import SwiftUI

/// The fold planes: the Symmetry menu (fills in the planes for a Platonic symmetry) and Fold
/// passes, then one group per plane (its direction as two angles, and a remove button), then
/// Add Plane, then Fold twice with its shift. The count stays within `Fractal.planeCountRange`. Order matters (each fold sees
/// the previous one's result), and new planes go at the end.
extension Inspector {
    var foldPlanesSection: some View {
        InspectorSection(title: "Fold Planes", isExpanded: $showsFoldPlanes, reset: {
            var fractal = state.scene.fractal
            let defaults = Fractal()
            fractal.planes = defaults.planes
            fractal.foldPasses = defaults.foldPasses
            fractal.foldsTwice = defaults.foldsTwice
            fractal.shiftBetweenFolds = defaults.shiftBetweenFolds
            state.set(\.fractal, to: fractal, actionName: "Reset Fold Planes")
        }) {
            symmetryRow
            foldPassesRow
            let planes = state.scene.fractal.planes
            ForEach(planes.indices, id: \.self) { index in
                planeRows(index)
            }
            LabeledContent("") {
                Button("Add Plane", systemImage: "plus") { FileMenu.afterEditing { addPlane() } }
                    .disabled(planes.count >= Fractal.planeCountRange.upperBound)
            }
            foldTwiceRows
        }
    }

    /// The menu names the current symmetry, worked out from the planes ("Custom" once a plane
    /// is edited by hand). Picking a symmetry and a centre place is one undo step.
    private var symmetryRow: some View {
        let current = Symmetry.matching(state.scene.fractal)?.name ?? "Custom"
        return LabeledContent("Symmetry") {
            Menu(current) {
                ForEach(Symmetry.allCases, id: \.self) { symmetry in
                    Menu(symmetry.name) {
                        ForEach(Symmetry.CentrePlace.allCases, id: \.self) { place in
                            Button("\(place.name): \(symmetry.shapeName(place))") {
                                FileMenu.afterEditing {
                                    state.set(\.fractal, to: state.scene.fractal.withSymmetry(symmetry, centreAt: place),
                                              actionName: "Set \(symmetry.name) Symmetry")
                                }
                            }
                        }
                    }
                }
            }
            .fixedSize()
            .help("Fill in the fold planes for a Platonic solid's symmetry and put the centre on one of its corners")
        }
    }

    private var foldPassesRow: some View {
        LabeledContent("Fold passes") {
            Stepper(value: sceneValue(\.fractal.foldPasses, actionName: "Change Fold Passes") {
                        $0.clamped(to: Fractal.foldPassRange)
                    },
                    in: Fractal.foldPassRange) {
                Text("\(state.scene.fractal.foldPasses)").monospacedDigit()
            }
            .accessibilityLabel("Fold passes")
        }
        .help("How many times each iteration goes through the planes. Icosahedral symmetry needs 5.")
    }

    /// The second fold: through the same planes again after a shift, as the folded
    /// megastructure does (abs, shift, abs, shift). The shift rows only show when it's on.
    @ViewBuilder private var foldTwiceRows: some View {
        // Xcode puts a checkbox's label beside it, in the right column.
        LabeledContent("") {
            Toggle("Fold twice", isOn: Binding(get: { state.scene.fractal.foldsTwice },
                                               set: { state.set(\.fractal.foldsTwice, to: $0,
                                                                actionName: $0 ? "Fold Twice" : "Fold Once") }))
                .help("Fold through the planes a second time in each iteration, after the shift below")
        }
        if state.scene.fractal.foldsTwice {
            // The full range: the megastructure's shifts are under 2.
            xyzRows("Shift between", \.fractal.shiftBetweenFolds,
                    range: FractalTransform.translationRange, slider: FractalTransform.translationRange,
                    actionName: "Change Shift Between Folds")
        }
    }

    private func planeRows(_ index: Int) -> some View {
        let name = "Plane \(index + 1)"
        return Group {
            LabeledContent(name) {
                HStack(spacing: 6) {
                    // Read-only: the direction the angles below give, for reference.
                    Text(vector(plane(index, in: state.scene.fractal).normal))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Button("Remove \(name)", systemImage: "minus.circle") { FileMenu.afterEditing { removePlane(index) } }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .disabled(state.scene.fractal.planes.count <= Fractal.planeCountRange.lowerBound)
                        .help("Remove this plane")
                }
            }
            planeAngleRow("Azimuth", \.azimuth, of: index, range: FoldPlane.azimuthRange,
                          actionName: "Change \(name) Azimuth")
            planeAngleRow("Elevation", \.elevation, of: index, range: FoldPlane.elevationRange,
                          actionName: "Change \(name) Elevation")
        }
    }

    /// One angle of plane `index`. Not a key path into the list: a row can outlive its plane
    /// (below), so reading and writing check the index.
    private func planeAngleRow(_ label: String, _ angle: WritableKeyPath<FoldPlane, Double>, of index: Int,
                               range: ClosedRange<Double>, actionName: String) -> some View {
        numberRow(label,
                  value: Binding(get: { plane(index, in: state.scene.fractal)[keyPath: angle] },
                                 set: { newValue in
                                     var fractal = state.scene.fractal
                                     guard fractal.planes.indices.contains(index) else { return }
                                     fractal.planes[index][keyPath: angle] = newValue.clamped(to: range)
                                     state.set(\.fractal, to: fractal, actionName: actionName)
                                 }),
                  slider: range, unit: "°", actionName: actionName)
    }

    /// The plane at `index`, or a stand-in while SwiftUI still shows a row for a plane
    /// that was just removed (an undo can shorten the list under it).
    private func plane(_ index: Int, in fractal: Fractal) -> FoldPlane {
        fractal.planes.indices.contains(index) ? fractal.planes[index] : FoldPlane.added
    }

    private func addPlane() {
        var fractal = state.scene.fractal
        guard fractal.planes.count < Fractal.planeCountRange.upperBound else { return }
        fractal.planes.append(FoldPlane.added)
        state.set(\.fractal, to: fractal, actionName: "Add Plane")
    }

    private func removePlane(_ index: Int) {
        var fractal = state.scene.fractal
        guard fractal.planes.count > Fractal.planeCountRange.lowerBound,
              fractal.planes.indices.contains(index) else { return }
        fractal.planes.remove(at: index)
        state.set(\.fractal, to: fractal, actionName: "Remove Plane")
    }
}
