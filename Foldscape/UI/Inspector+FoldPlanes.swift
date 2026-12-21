import SwiftUI

/// The fold planes: the Symmetry menu (fills in the planes for a Platonic symmetry) and Fold
/// passes, then one group per plane (its direction as two angles, and a remove button), then
/// Add Plane, then Fold twice with its shift. The count stays within `Fractal.planeCountRange`. Order matters (each fold sees
/// the previous one's result), and new planes go at the end.
extension Inspector {
    var foldPlanesSection: some View {
        InspectorSection(title: "Fold Planes", isExpanded: $showsFoldPlanes, reset: {
            resetFractal(.foldPlanes, actionName: "Reset Fold Planes")
        }, status: InspectorStatus.foldPlanes(state.scene.fractal),
                         marks: ["fractal.planes", "fractal.foldPasses", "fractal.mengerFold", "fractal.mengerOffset",
                                 "fractal.foldsTwice", "fractal.midFoldSplit", "fractal.rotateBetweenFolds",
                                 "fractal.shiftBetweenFolds"]) {
            symmetryRow
                .marked("fractal.planes")
            foldPassesRow
                .marked("fractal.foldPasses")
            mengerFoldRows
            midFoldRows
            let planes = state.scene.fractal.planes
            InspectorDisclosure(
                title: "Mirror planes",
                summary: "\(planes.count) planes",
                animatedPaths: ["fractal.planes"],
                isExpanded: $showsFoldPlaneList,
                help: "Show or hide individual mirror-plane normals, angles, and offsets."
            ) {
                ForEach(planes.indices, id: \.self) { index in
                    planeRows(index)
                }
                row("", help: "Adds another mirror, up to 7. Each one changes the whole shape; the Symmetry menu then says Custom.") {
                    Button("Add Plane", systemImage: "plus") { FileMenu.afterEditing { addPlane() } }
                        .disabled(planes.count >= Fractal.planeCountRange.upperBound)
                }
            }
        }
    }

    /// The menu names the current symmetry, worked out from the planes ("Custom" once a plane
    /// is edited by hand). Picking a symmetry and a centre place is one undo step.
    private var symmetryRow: some View {
        let current = Symmetry.matching(state.scene.fractal)?.name ?? "Custom"
        return row("Symmetry", help: "The quickest way to a new shape: sets the mirrors to the symmetry of a regular solid and puts the center on its corner, edge, face or in between.") {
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
        }
    }

    private var foldPassesRow: some View {
        row("Fold passes", help: "How many times each copy goes through the mirrors. Most symmetries need 1; Icosahedral needs 5 to come out whole.") {
            Stepper(value: sceneValue(\.fractal.foldPasses, actionName: "Change Fold Passes") {
                        $0.clamped(to: Fractal.foldPassRange)
                    },
                    in: Fractal.foldPassRange) {
                Text("\(state.scene.fractal.foldPasses)").monospacedDigit()
            }
            .accessibilityLabel("Fold passes")
        }
    }

    /// Conditional-Z Menger fold (Knighty's Menger3, step 59). The split slider also shows when
    /// Hybrid Schedule turns Menger fold on for detail iterations so its split stays adjustable.
    @ViewBuilder private var mengerFoldRows: some View {
        let fractal = state.scene.fractal
        let showsSplit = fractal.mengerFold || (fractal.schedule.isEnabled && fractal.schedule.mengerFold)
            || state.filtersInspector
        toggleRow("Menger fold", isOn: fractal.mengerFold,
                  help: "Mirrors z after scaling to carve cross-cut Menger sponge cubes, bone struts, and open architectural lattices.") {
            state.set(\.fractal.mengerFold, to: $0, actionName: $0 ? "Turn On Menger Fold" : "Turn Off Menger Fold")
        }
        .marked("fractal.mengerFold")
        if showsSplit {
            numberRow("Menger split", \.fractal.mengerOffset, range: Fractal.mengerOffsetRange, bar: .mengerOffset,
                      actionName: "Change Menger Split",
                      help: "Moves the Menger mirror along z. 0.5 makes the classic sponge; lower values widen windows into airy ribs, higher ones thicken beams.")
                .marked("fractal.mengerOffset")
        }
    }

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

    /// Interleaved mid-fold transform (step 59): off, repeating all mirrors after a mid-fold
    /// rotation and shift (classic Fold twice), or splitting the mirror list into two subsets with
    /// the rotation and shift right between them.
    @ViewBuilder private var midFoldRows: some View {
        let fractal = state.scene.fractal
        let maxSplit = max(fractal.planes.count - 1, 1)
        row("Mid-fold", help: "Inserts a rotation and shift between mirrors: Repeat all mirrors every plane twice (megastructures), or Split planes divides the mirror list into two halves.") {
            Menu(midFoldMode.name) {
                Button("Off") { FileMenu.afterEditing { setMidFoldMode(.off) } }
                Button("Repeat all") { FileMenu.afterEditing { setMidFoldMode(.repeatAll) } }
                Button("Split planes") { FileMenu.afterEditing { setMidFoldMode(.splitPlanes) } }
            }
            .fixedSize()
        }
        .marked("fractal.foldsTwice", "fractal.midFoldSplit")
        if fractal.foldsTwice || state.filtersInspector {
            if fractal.midFoldSplit > 0 || state.filtersInspector {
                let lower = state.filtersInspector ? 0 : 1
                let split = fractal.midFoldSplit.clamped(to: lower...maxSplit)
                row("Split after", help: "Runs planes 1 through this number, applies Rotate and Shift between, then runs the remaining mirrors.") {
                    Stepper(value: Binding(get: { split }, set: { newValue in
                        var updated = state.scene.fractal
                        updated.midFoldSplit = newValue.clamped(to: lower...max(updated.planes.count - 1, 1))
                        state.set(\.fractal, to: updated, actionName: "Change Mid-Fold Split")
                    }), in: lower...maxSplit) {
                        Text(split == 0 ? "Repeat all" : "\(split) of \(fractal.planes.count)").monospacedDigit()
                    }
                    .accessibilityLabel("Split after plane")
                }
                .marked("fractal.midFoldSplit")
            }
            xyzRows("Rotate between", \.fractal.rotateBetweenFolds,
                    range: FractalTransform.rotationRange, slider: SliderTravel.midFoldRotation.range, unit: "°",
                    actionName: "Change Rotate Between Folds", mark: "fractal.rotateBetweenFolds",
                    help: "Turns each copy between its two mirror groups. Even a small twist turns cubic lattices into ribbed vaults and pleated shells.")
            // The full range: the megastructure's shifts are under 2.
            xyzRows("Shift between", \.fractal.shiftBetweenFolds,
                    range: FractalTransform.translationRange, slider: FractalTransform.translationRange,
                    actionName: "Change Shift Between Folds", mark: "fractal.shiftBetweenFolds",
                    help: "Moves each copy between its two mirror groups. Small changes rearrange the whole structure.")
        }
    }

    private func setMidFoldMode(_ mode: MidFoldMode) {
        var updated = state.scene.fractal
        switch mode {
        case .off:
            updated.foldsTwice = false
            state.set(\.fractal, to: updated, actionName: "Turn Off Mid-Fold")
        case .repeatAll:
            updated.foldsTwice = true
            updated.midFoldSplit = 0
            state.set(\.fractal, to: updated, actionName: "Repeat All Folds")
        case .splitPlanes:
            updated.foldsTwice = true
            let upper = max(updated.planes.count - 1, 1)
            if updated.midFoldSplit <= 0 || updated.midFoldSplit > upper {
                updated.midFoldSplit = max(1, min(updated.planes.count / 2, upper))
            }
            state.set(\.fractal, to: updated, actionName: "Split Fold Planes")
        }
    }

    private func planeRows(_ index: Int) -> some View {
        let name = "Plane \(index + 1)"
        return Group {
            row(name, help: "The direction this mirror faces, as x, y and z. Set it with the angles below, and slide it from the center with Offset.") {
                HStack(spacing: 6) {
                    // Read-only: the direction the angles below give, for reference.
                    Text(vector(plane(index, in: state.scene.fractal).normal))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Button("Remove \(name)", systemImage: "minus.circle") { FileMenu.afterEditing { removePlane(index) } }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .disabled(state.scene.fractal.planes.count <= Fractal.planeCountRange.lowerBound)
                        .help("Removes this mirror. At least 2 stay.")
                }
            }
            .marked("fractal.planes[\(index)]")
            planeAngleRow("Azimuth", \.azimuth, of: index, range: FoldPlane.azimuthRange,
                          actionName: "Change \(name) Azimuth",
                          help: "Swings this mirror around the up-down axis, like a door on its hinges. Moving any mirror changes the whole shape.")
                .marked("fractal.planes[\(index)].normal")
            planeAngleRow("Elevation", \.elevation, of: index, range: FoldPlane.elevationRange,
                          actionName: "Change \(name) Elevation",
                          help: "Tilts which way this mirror faces: 0 stands it upright, 90 or −90 lays it flat.")
                .marked("fractal.planes[\(index)].normal")
            planeOffsetRow(of: index, actionName: "Change \(name) Offset")
                .marked("fractal.planes[\(index)].offset")
        }
    }

    /// One angle of plane `index`. Not a key path into the list: a row can outlive its plane
    /// (below), so reading and writing check the index.
    private func planeAngleRow(_ label: String, _ angle: WritableKeyPath<FoldPlane, Double>, of index: Int,
                               range: ClosedRange<Double>, actionName: String, help: String) -> some View {
        let fallback = defaultPlane(at: index)[keyPath: angle]
        return numberRow(label,
                  value: Binding(get: { plane(index, in: state.scene.fractal)[keyPath: angle] },
                                 set: { newValue in
                                     var fractal = state.scene.fractal
                                     guard fractal.planes.indices.contains(index) else { return }
                                     fractal.planes[index][keyPath: angle] = newValue.clamped(to: range)
                                     state.set(\.fractal, to: fractal, actionName: actionName)
                                 }),
                  bar: SliderTravel(range: range), unit: "°", actionName: actionName,
                  defaultValue: fallback,
                  onReset: {
                      var fractal = state.scene.fractal
                      guard fractal.planes.indices.contains(index) else { return }
                      fractal.planes[index][keyPath: angle] = fallback
                      state.set(\.fractal, to: fractal, actionName: "Reset Plane \(index + 1) \(label)")
                  },
                  help: help)
    }

    /// Signed distance of plane `index` from the origin.
    private func planeOffsetRow(of index: Int, actionName: String) -> some View {
        let fallback = defaultPlane(at: index).offset
        return numberRow("Offset",
                  value: Binding(get: { plane(index, in: state.scene.fractal).offset },
                                 set: { newValue in
                                     var fractal = state.scene.fractal
                                     guard fractal.planes.indices.contains(index) else { return }
                                     fractal.planes[index].offset = newValue.clamped(to: FoldPlane.offsetRange)
                                     state.set(\.fractal, to: fractal, actionName: actionName)
                                 }),
                  bar: .planeOffset, actionName: actionName,
                  defaultValue: fallback,
                  onReset: {
                      var fractal = state.scene.fractal
                      guard fractal.planes.indices.contains(index) else { return }
                      fractal.planes[index].offset = fallback
                      state.set(\.fractal, to: fractal, actionName: "Reset Plane \(index + 1) Offset")
                  },
                  help: "Slides this mirror along its direction. Negative values widen the shape into hollow cages and cratered webs; positive values tighten and carve it inward.")
    }

    /// The resting default for plane `index`: the default fractal's plane when within its count,
    /// or `FoldPlane.added` for extra planes.
    private func defaultPlane(at index: Int) -> FoldPlane {
        let defaults = Self.defaultScene.fractal.planes
        return defaults.indices.contains(index) ? defaults[index] : FoldPlane.added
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
        fractal.midFoldSplit = fractal.midFoldSplit.clamped(to: 0...max(fractal.planes.count - 1, 0))
        state.set(\.fractal, to: fractal, actionName: "Remove Plane")
    }
}
