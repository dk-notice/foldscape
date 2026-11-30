import SwiftUI

/// The fold planes: the Symmetry menu (fills in the planes for a Platonic symmetry) and Fold
/// passes, then one group per plane (its direction as two angles, and a remove button), then
/// Add Plane, then Fold twice with its shift. The count stays within `Fractal.planeCountRange`. Order matters (each fold sees
/// the previous one's result), and new planes go at the end.
extension Inspector {
    var foldPlanesSection: some View {
        InspectorSection(title: "Fold Planes", isExpanded: $showsFoldPlanes, reset: {
            var fractal = state.scene.fractal
            fractal.planes = Fractal().planes
            fractal.foldPasses = Fractal().foldPasses
            fractal.foldsTwice = Fractal().foldsTwice
            fractal.shiftBetweenFolds = Fractal().shiftBetweenFolds
            state.setFractal(fractal, actionName: "Reset Fold Planes")
        }) {
            symmetryRow
            foldPassesRow
            let planes = state.scene.fractal.planes
            ForEach(planes.indices, id: \.self) { index in
                planeRows(index)
            }
            LabeledContent("") {
                Button("Add Plane", systemImage: "plus") { addPlane() }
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
                                state.setFractal(state.scene.fractal.withSymmetry(symmetry, centreAt: place),
                                                 actionName: "Set \(symmetry.name) Symmetry")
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
            Stepper(value: Binding(get: { state.scene.fractal.foldPasses },
                                   set: { newValue in
                                       var fractal = state.scene.fractal
                                       fractal.foldPasses = newValue.clamped(to: Fractal.foldPassRange)
                                       state.setFractal(fractal, actionName: "Change Fold Passes")
                                   }),
                    in: Fractal.foldPassRange) {
                Text("\(state.scene.fractal.foldPasses)").monospacedDigit()
            }
        }
        .help("How many times each iteration goes through the planes. Icosahedral symmetry needs 5.")
    }

    /// The second fold: through the same planes again after a shift, as the folded
    /// megastructure does (abs, shift, abs, shift). The shift rows only show when it's on.
    @ViewBuilder private var foldTwiceRows: some View {
        // Xcode puts a checkbox's label beside it, in the right column.
        LabeledContent("") {
            Toggle("Fold twice", isOn: Binding(get: { state.scene.fractal.foldsTwice },
                                               set: { newValue in
                                                   var fractal = state.scene.fractal
                                                   fractal.foldsTwice = newValue
                                                   state.setFractal(fractal, actionName: newValue ? "Fold Twice" : "Fold Once")
                                               }))
                .help("Fold through the planes a second time in each iteration, after the shift below")
        }
        if state.scene.fractal.foldsTwice {
            // Ids far from the plane rows' (which are plane indices).
            ForEach(100..<103, id: \.self) { row in
                let axis = row - 100
                fractalRow("Shift between \(Self.axisNames[axis])", Self.betweenFoldsAxis(axis),
                           // The full range: the megastructure's shifts are about ±1.8.
                           FractalTransform.translationRange, slider: FractalTransform.translationRange,
                           actionName: "Change Shift Between Folds")
            }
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
                    Button("Remove \(name)", systemImage: "minus.circle") { removePlane(index) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .disabled(state.scene.fractal.planes.count <= Fractal.planeCountRange.lowerBound)
                        .help("Remove this plane")
                }
            }
            fractalRow("Azimuth",
                       get: { plane(index, in: $0).azimuth },
                       set: { fractal, value in
                           if fractal.planes.indices.contains(index) { fractal.planes[index].azimuth = value }
                       },
                       FoldPlane.azimuthRange, slider: FoldPlane.azimuthRange, unit: "°",
                       actionName: "Change \(name) Azimuth")
            fractalRow("Elevation",
                       get: { plane(index, in: $0).elevation },
                       set: { fractal, value in
                           if fractal.planes.indices.contains(index) { fractal.planes[index].elevation = value }
                       },
                       FoldPlane.elevationRange, slider: FoldPlane.elevationRange, unit: "°",
                       actionName: "Change \(name) Elevation")
        }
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
        state.setFractal(fractal, actionName: "Add Plane")
    }

    private func removePlane(_ index: Int) {
        var fractal = state.scene.fractal
        guard fractal.planes.count > Fractal.planeCountRange.lowerBound,
              fractal.planes.indices.contains(index) else { return }
        fractal.planes.remove(at: index)
        state.setFractal(fractal, actionName: "Remove Plane")
    }
}
