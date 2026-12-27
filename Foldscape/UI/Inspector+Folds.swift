import SwiftUI

/// The Fractal tab's Folds section (step 69b-1; Fold Planes and Box & Sphere before): the three
/// optional folds, each a switch with its numbers beside it, then the mirror planes in a
/// disclosure, with how many times each copy passes through them. The mirrors run first in
/// every iteration, then the box fold and the sphere fold (step 47a, the Mandelbox's own two),
/// and the Menger fold after the scaling (step 59).
///
/// The Menger split, the box fold's limit and the sphere fold's radii also serve Detail
/// Iterations' own switches (UI-022 of the inspector review): each is one stored value, shown
/// here while the main fold is on, there while the detail fold is on, and in both with a line
/// saying so. Their tiles are made once, below, for both sections.
extension Inspector {
    var foldsSection: some View {
        let fractal = state.scene.fractal
        let detail = fractal.schedule.isEnabled ? fractal.schedule : nil
        return InspectorSection(title: "Folds", isExpanded: $showsFolds, reset: {
            resetFractal(.folds, actionName: "Reset Folds")
        }, status: InspectorStatus.folds(fractal),
                                marks: ["fractal.planes", "fractal.foldPasses", "fractal.mengerFold", "fractal.mengerOffset",
                                        "fractal.boxFold", "fractal.boxFoldLimit", "fractal.sphereFold",
                                        "fractal.sphereInnerRadius", "fractal.sphereOuterRadius"]) {
            groupRows(marks: ["fractal.mengerFold", "fractal.mengerOffset", "fractal.boxFold",
                              "fractal.boxFoldLimit", "fractal.sphereFold",
                              "fractal.sphereInnerRadius", "fractal.sphereOuterRadius"]) {
                // With "only animated" on, a number shows wherever it changes in the clip, its
                // fold on or not.
                ScrubFieldRow(marks: ["fractal.mengerFold", "fractal.mengerOffset"]) {
                    foldSwitch("Menger", isOn: fractal.mengerFold,
                               help: "Mirrors z after scaling to carve cross-cut Menger sponge cubes, bone struts, and open architectural lattices. Does nothing at Scale 1 or with Center Z at 0.") {
                        state.set(\.fractal.mengerFold, to: $0, actionName: $0 ? "Turn On Menger Fold" : "Turn Off Menger Fold")
                    }
                    .marked("fractal.mengerFold")
                    if fractal.mengerFold || state.filtersInspector { mengerSplitTile } else { tileGap }
                    tileGap
                }
                if fractal.mengerFold, detail?.mengerFold == true { sharedNote("Split is shared with Detail") }
                ScrubFieldRow(marks: ["fractal.boxFold", "fractal.boxFoldLimit"]) {
                    foldSwitch("Box", isOn: fractal.boxFold,
                               help: "Folds each copy back where it pokes out of a cube, as if the cube's faces were mirrors. Best with Sphere on too: together they make rounded, porous, Mandelbox-like shapes. On its own it often swells the shape into a solid block.") {
                        state.set(\.fractal.boxFold, to: $0, actionName: $0 ? "Turn On Box Fold" : "Turn Off Box Fold")
                    }
                    .marked("fractal.boxFold")
                    if fractal.boxFold || state.filtersInspector { boxLimitTile } else { tileGap }
                    tileGap
                }
                if fractal.boxFold, detail?.boxFold == true { sharedNote("Limit is shared with Detail") }
                ScrubFieldRow(marks: ["fractal.sphereFold", "fractal.sphereOuterRadius", "fractal.sphereInnerRadius"]) {
                    foldSwitch("Sphere", isOn: fractal.sphereFold,
                               help: "Turns space inside out within a ball, so copies come out rounder and full of hollows. On its own it changes most shapes little; with Box on too it makes rounded, porous, Mandelbox-like shapes. Does nothing while Inner equals Outer.") {
                        state.set(\.fractal.sphereFold, to: $0, actionName: $0 ? "Turn On Sphere Fold" : "Turn Off Sphere Fold")
                    }
                    .marked("fractal.sphereFold")
                    if fractal.sphereFold || state.filtersInspector {
                        sphereOuterTile
                        sphereInnerTile
                    } else {
                        tileGap
                        tileGap
                    }
                }
                if fractal.sphereFold, detail?.sphereFold == true { sharedNote("Outer and Inner are shared with Detail") }
            }
            mirrorPlanes
        }
    }

    // MARK: The folds' switches and numbers

    /// A fold's checkbox, as wide as a number tile, so the tiles beside it keep their columns.
    func foldSwitch(_ title: String, isOn: Bool, help: String, set: @escaping (Bool) -> Void) -> some View {
        checkbox(title, isOn: isOn, help: help, set: set)
            // Outside a labelled row a checkbox would take the inspector's row style itself,
            // its title right-aligned in the label column.
            .toggleStyle(.checkbox)
            .labeledContentStyle(.automatic)
            .controlSize(.small)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The room of a number tile with nothing in it: a fold that is off keeps its switch in
    /// the first column. Not with "only animated" on, where what is left of a row widens.
    @ViewBuilder var tileGap: some View {
        if !state.filtersInspector {
            Color.clear.frame(maxWidth: .infinity).frame(height: 1)
        }
    }

    /// Under a number that two sections show: which other one edits the same value. Not with
    /// "only animated" on, where the number itself may not be showing.
    @ViewBuilder func sharedNote(_ text: String) -> some View {
        if !state.filtersInspector {
            Text(text)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    var mengerSplitTile: some View {
        scrubField("Split", \.fractal.mengerOffset, range: Fractal.mengerOffsetRange, bar: .mengerOffset,
                   actionName: "Change Menger Split",
                   help: "Moves the Menger mirror along z. 0.5 makes the classic sponge; lower values widen windows into airy ribs, higher ones thicken beams.")
            .marked("fractal.mengerOffset")
    }

    var boxLimitTile: some View {
        scrubField("Limit", \.fractal.boxFoldLimit, range: Fractal.boxFoldLimitRange, bar: .boxFoldLimit,
                   actionName: "Change Box Fold Limit",
                   help: "Half the width of the mirrored cube. Lower values shrink the shape into scattered clusters; higher ones swell it into a big, lumpy mass.")
            .marked("fractal.boxFoldLimit")
    }

    var sphereOuterTile: some View {
        sphereRadiusTile("Outer", \.sphereOuterRadius, bar: .sphereOuterRadius, actionName: "Change Sphere Outer Radius",
                         help: "How big the ball is that turns inside out. Around 1 gives the bubbly look; bigger can break the shape into scattered pieces. 0: no effect.")
            .marked("fractal.sphereOuterRadius")
    }

    var sphereInnerTile: some View {
        sphereRadiusTile("Inner", \.sphereInnerRadius, bar: .sphereInnerRadius, actionName: "Change Sphere Inner Radius",
                         help: "Inside this the ball stops turning inside out and only enlarges evenly. Lower gives finer, busier bubbles; at Outer the sphere fold does nothing. Never more than Outer.")
            .marked("fractal.sphereInnerRadius")
    }

    private func sphereRadiusTile(_ label: String, _ radius: WritableKeyPath<Fractal, Double>, bar: SliderTravel,
                                  actionName: String, help: String) -> ScrubField {
        let resting = Self.defaultScene.fractal[keyPath: radius]
        return ScrubField(label: label, value: sphereRadius(radius, actionName: actionName), travel: bar, help: help,
                          defaultValue: resting,
                          onReset: { setSphereRadius(radius, to: resting, actionName: "Reset Sphere \(label) Radius") },
                          onDrag: drag(actionName))
    }

    /// One of the sphere fold's radii. The inner radius stays no bigger than the outer one: raising
    /// the inner past it stops there, and lowering the outer below it takes the inner down too.
    func sphereRadius(_ radius: WritableKeyPath<Fractal, Double>, actionName: String) -> Binding<Double> {
        Binding(get: { state.scene.fractal[keyPath: radius] },
                set: { setSphereRadius(radius, to: $0.clamped(to: Fractal.sphereRadiusRange), actionName: actionName) })
    }

    private func setSphereRadius(_ radius: WritableKeyPath<Fractal, Double>, to newValue: Double, actionName: String) {
        state.change(\.fractal, actionName: actionName) {
            $0[keyPath: radius] = newValue
            $0.sphereInnerRadius = min($0.sphereInnerRadius, $0.sphereOuterRadius)
        }
    }

    // MARK: The mirror planes

    /// Passes, then one group per plane (its direction as two angles, its offset, and a remove
    /// button). The count stays within `Fractal.planeCountRange`. Order matters (each fold sees
    /// the previous one's result): new planes go at the end, and a plane's arrows move it.
    private var mirrorPlanes: some View {
        let fractal = state.scene.fractal
        let planes = fractal.planes
        return InspectorDisclosure(
            title: "Mirror Planes",
            summary: "\(planes.count) planes · \(fractal.foldPasses) \(fractal.foldPasses == 1 ? "pass" : "passes")",
            animatedPaths: ["fractal.planes", "fractal.foldPasses"],
            isExpanded: $showsFoldPlaneList,
            help: "Show or hide each mirror's angles and offset, and how many times a copy passes through the mirrors."
        ) {
            ScrubFieldRow(marks: ["fractal.foldPasses"]) {
                wholeNumberField("Passes", \.fractal.foldPasses, range: Fractal.foldPassRange,
                                 actionName: "Change Fold Passes",
                                 help: "How many times each copy goes through the mirrors. Most symmetries need 1; Icosahedral needs 5 to come out whole. Picking a Symmetry sets it.")
                    .marked("fractal.foldPasses")
                if !state.filtersInspector {
                    ControlButton("Add Plane", systemImage: "plus") { FileMenu.afterEditing { addPlane() } }
                        .controlSize(.small)
                        .disabled(planes.count >= Fractal.planeCountRange.upperBound)
                        .help("Adds another mirror, up to 7. Each one changes the whole shape; Fractal's Symmetry menu then says Custom.")
                        .fixedSize()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            ForEach(planes.indices, id: \.self) { index in
                planeRows(index)
            }
        }
    }

    private func planeRows(_ index: Int) -> some View {
        let name = "Plane \(index + 1)"
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(name)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                if !state.filtersInspector {
                    moveButton(index, by: -1)
                    moveButton(index, by: 1)
                    ControlButton("Remove \(name)", systemImage: "minus.circle") { FileMenu.afterEditing { removePlane(index) } }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .disabled(state.scene.fractal.planes.count <= Fractal.planeCountRange.lowerBound)
                        .help("Removes this mirror. At least 2 stay.")
                }
            }
            // Read-only: the direction the angles below give, for reference.
            .help("This mirror faces \(vector(plane(index, in: state.scene.fractal).normal)), as x, y and z. Set it with the angles below, and slide it from the center with Offset.")
            .marked("fractal.planes[\(index)]")
            ScrubFieldRow(marks: ["fractal.planes[\(index)].normal", "fractal.planes[\(index)].offset"]) {
                planeTile("Azimuth", \.azimuth, of: index, range: FoldPlane.azimuthRange, unit: "°",
                          actionName: "Change \(name) Azimuth",
                          help: "Swings this mirror around the up-down axis, like a door on its hinges. Moving any mirror changes the whole shape.")
                    .marked("fractal.planes[\(index)].normal")
                planeTile("Elevation", \.elevation, of: index, range: FoldPlane.elevationRange, unit: "°",
                          actionName: "Change \(name) Elevation",
                          help: "Tilts which way this mirror faces: 0 stands it upright, 90 or −90 lays it flat.")
                    .marked("fractal.planes[\(index)].normal")
                planeTile("Offset", \.offset, of: index, range: FoldPlane.offsetRange, bar: .planeOffset,
                          actionName: "Change \(name) Offset",
                          help: "Slides this mirror along its direction. Negative values widen the shape into hollow cages and cratered webs; positive values tighten and carve it inward.")
                    .marked("fractal.planes[\(index)].offset")
            }
        }
        // Every plane has the same tiles, so the control channel names them by plane too.
        .environment(\.controlSection, "Folds/\(name)")
        .shownWhenAnimated(["fractal.planes[\(index)]"])
    }

    /// The arrow that swaps plane `index` with the one before it (`step` −1) or after it (1).
    /// Arrows, not a drag: the tiles below take every press for scrubbing, the list holds seven
    /// planes at most, and a button is one the control channel can press (step 69b-2).
    private func moveButton(_ index: Int, by step: Int) -> some View {
        let name = "Plane \(index + 1)"
        let direction = step < 0 ? "Up" : "Down"
        return ControlButton("Move \(name) \(direction)", systemImage: step < 0 ? "chevron.up" : "chevron.down") {
            FileMenu.afterEditing {
                state.change(\.fractal, actionName: "Move \(name) \(direction)") { $0.movePlane(at: index, by: step) }
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .disabled(!state.scene.fractal.planes.indices.contains(index + step))
        .help(step < 0
              ? "Moves this mirror one place earlier. The mirrors fold in order, so the shape changes."
              : "Moves this mirror one place later. The mirrors fold in order, so the shape changes.")
    }

    /// One number of plane `index`: an angle or its offset (signed distance from the origin).
    /// Not a key path into the list: a tile can outlive its plane (below), so reading and writing
    /// check the index. `bar`: the tile's travel, the whole `range` unless given.
    private func planeTile(_ label: String, _ value: WritableKeyPath<FoldPlane, Double>, of index: Int,
                           range: ClosedRange<Double>, bar: SliderTravel? = nil, unit: String = "",
                           actionName: String, help: String) -> ScrubField {
        let fallback = defaultPlane(at: index)[keyPath: value]
        return ScrubField(label: label,
                          value: Binding(get: { plane(index, in: state.scene.fractal)[keyPath: value] },
                                         set: { newValue in
                                             changePlane(index, actionName: actionName) {
                                                 $0[keyPath: value] = newValue.clamped(to: range)
                                             }
                                         }),
                          travel: bar ?? SliderTravel(range: range), help: help,
                          format: .number.precision(.fractionLength(unit == "°" ? 0...2 : 0...3)),
                          defaultValue: fallback,
                          onReset: {
                              changePlane(index, actionName: "Reset Plane \(index + 1) \(label)") { $0[keyPath: value] = fallback }
                          },
                          onDrag: drag(actionName), unit: unit)
    }

    /// Changes plane `index`, if it's still there.
    private func changePlane(_ index: Int, actionName: String, _ change: (inout FoldPlane) -> Void) {
        state.change(\.fractal, actionName: actionName) {
            guard $0.planes.indices.contains(index) else { return }
            change(&$0.planes[index])
        }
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
        state.change(\.fractal, actionName: "Add Plane") {
            guard $0.planes.count < Fractal.planeCountRange.upperBound else { return }
            $0.planes.append(FoldPlane.added)
        }
    }

    private func removePlane(_ index: Int) {
        state.change(\.fractal, actionName: "Remove Plane") {
            guard $0.planes.count > Fractal.planeCountRange.lowerBound,
                  $0.planes.indices.contains(index) else { return }
            $0.planes.remove(at: index)
            $0.midFoldSplit = $0.midFoldSplit.clamped(to: 0...max($0.planes.count - 1, 0))
        }
    }
}
