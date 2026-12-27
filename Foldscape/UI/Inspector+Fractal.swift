import SwiftUI

/// The Fractal tab's Fractal section: which regular solid it is built on (the Symmetry and Form
/// menus), how many times the folds repeat, how much each repeat shrinks, and the point it
/// shrinks about.
extension Inspector {
    var fractalSection: some View {
        InspectorSection(title: "Fractal", isExpanded: $showsFractal,
                         reset: { resetFractal(.fractal, actionName: "Reset Fractal") },
                         status: InspectorStatus.fractal(state.scene.fractal),
                         // The planes too, for the Symmetry menu: a clip that animates only
                         // the mirrors must still show it under "only animated".
                         marks: ["fractal.planes", "fractal.iterations", "fractal.scale", "fractal.centre",
                                 "fractal.foldSmoothness"]) {
            symmetryAndFormMenus
            // Two rows of three number tiles (step 68b, the first section laid out this way).
            ScrubFieldRow(marks: ["fractal.iterations", "fractal.scale", "fractal.foldSmoothness"]) {
                iterationsTile
                    .marked("fractal.iterations")
                scrubField("Scale", \.fractal.scale, range: Fractal.scaleRange, bar: SliderTravel(range: Fractal.scaleRange),
                           help: "How much smaller each copy is than the one before. At 2, each copy is half the size. About 2 to 3 gives an airy fractal, lower fills it in towards a solid, 1 doesn't shrink at all. Does nothing at 0 iterations.")
                    .marked("fractal.scale")
                    // With no iterations there are no copies to shrink (measured on step
                    // 69a-2's sheets: no pixel changes). Softness stays: it still shows faintly.
                    .disabled(scaleDoesNothing)
                scrubField("Softness", \.fractal.foldSmoothness, range: Fractal.foldSmoothnessRange, bar: .foldSmoothness,
                           help: "Rounds the sharp creases where the mirrors meet into soft, organic curves. 0 keeps crisp edges; higher values melt the shape like coral or eroded stone. The tile scrubs to 0.3; type a number for more.")
                    .marked("fractal.foldSmoothness")
            }
            ScrubFieldRow(marks: ["fractal.centre"]) {
                centreField("Center X", \.x, mark: "fractal.centre", index: 0)
                centreField("Center Y", \.y, mark: "fractal.centre", index: 1)
                centreField("Center Z", \.z, mark: "fractal.centre", index: 2)
            }
            // Scaling by 1 about any point changes nothing, and neither does a point no copy
            // shrinks towards. Kept live while keys or a Mixer B exist (`dimsInertControls`).
            .disabled((state.scene.fractal.scale == 1 || isBaseShapeOnly) && dimsInertControls)
        }
    }

    /// No iterations: the picture is the bare base shape.
    private var isBaseShapeOnly: Bool { state.scene.fractal.iterations == 0 }

    /// Scale and Center change nothing with no iterations, so their tiles dim (`dimsInertControls`
    /// keeps them live while the clip has keys or the Mixer a scene B).
    private var scaleDoesNothing: Bool {
        isBaseShapeOnly && dimsInertControls
    }

    /// Center's speeds (step 69a-2, from a sheet of Center Y in steps of 0.025, each a visible
    /// change): a quarter of what the ±2 bar would give a scrub, and an arrow key one such step.
    static let centrePerPoint = 0.005, centreNudge = 0.025

    /// Symmetry and Form side by side (step 69a-1; one menu with a submenu per symmetry in
    /// Fold Planes before). Symmetry names the mirrors, worked out from the planes ("Custom"
    /// once one is edited by hand); Form names where the center sits among them, worked out
    /// from its direction ("Custom" once it is moved off a named place).
    private var symmetryAndFormMenus: some View {
        let fractal = state.scene.fractal
        let symmetry = Symmetry.matching(fractal)
        let place = symmetry?.place(of: fractal.centre)
        return HStack(alignment: .top, spacing: 4) {
            // Picking a symmetry keeps the form: a Face stays a Face. A Custom center has
            // none to keep and goes to the Vertex, where Reset puts it.
            menuTile("Symmetry", title: symmetry?.name ?? "Custom", current: symmetry?.name ?? "Custom",
                     help: "The quickest way to a new shape: sets the mirrors to the symmetry of a regular solid. Custom: the mirrors were edited by hand in Folds.",
                     items: Symmetry.allCases.map { picked in
                         .option(ControlOption(title: picked.name) {
                             FileMenu.afterEditing {
                                 state.change(\.fractal, actionName: "Set \(picked.name) Symmetry") {
                                     $0 = $0.withSymmetry(picked, centreAt: place ?? .vertex)
                                 }
                             }
                         })
                     })
                .marked("fractal.planes")
            // The button shows the short name: "Truncated icosahedron (football)" is wider
            // than half a 280-point panel. The menu's items name the solid.
            menuTile("Form", title: place?.name ?? "Custom",
                     current: place.map { formTitle($0, in: symmetry) } ?? "Custom",
                     help: "Which solid of that symmetry the shape is built on: puts the center on its corner, edge, face or in between. Custom: the center was moved by hand.",
                     items: Symmetry.CentrePlace.allCases.map { picked in
                         .option(ControlOption(title: formTitle(picked, in: symmetry)) {
                             FileMenu.afterEditing {
                                 guard let symmetry else { return }
                                 state.change(\.fractal, actionName: "Set \(symmetry.shapeName(picked)) Form") {
                                     $0 = $0.withCentre(at: picked, of: symmetry)
                                 }
                             }
                         })
                     })
                // Mirrors edited by hand have no named places for a center to be on.
                .disabled(symmetry == nil)
                .marked("fractal.centre")
        }
        .environment(\.marksInsideTile, true)
        .shownWhenAnimated(["fractal.planes", "fractal.centre"])
    }

    /// A Form menu item: the place and the solid it gives, "Face: Icosahedron".
    private func formTitle(_ place: Symmetry.CentrePlace, in symmetry: Symmetry?) -> String {
        symmetry.map { "\(place.name): \($0.shapeName(place))" } ?? place.name
    }

    /// A menu laid out as a number tile is: its name small above, the current choice below,
    /// half the panel wide.
    /// `current` is the chosen item's own title, for the control channel.
    func menuTile(_ name: String, title: String, current: String, help: String,
                          items: [ControlMenu.Item]) -> some View {
        controlTile(name, help: help) {
            ControlMenu(name: name, title: title, current: current, items: items)
        }
    }

    /// A control that isn't a number (a menu, a picker), named and framed as a number tile is
    /// (`ScrubField`: the same padding, background and border), so a row that mixes the two
    /// reads as one row.
    func controlTile<Content: View>(_ name: String, help: String,
                                    @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(name).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            // The tile is the outline: a menu keeps its title and arrows without a button's
            // own, which would make the tile taller than a number's and leave "Use Main" no room.
            content()
                .menuStyle(.borderlessButton)
                .buttonStyle(.borderless)
                .controlSize(.small)
                .labelsHidden()
                .fixedSize()
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        // As tall as the number tiles beside it (`ScrubFieldRow` keeps the row to their height).
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.primary.opacity(0.07), in: .rect(cornerRadius: 5))
        .overlay {
            RoundedRectangle(cornerRadius: 5).strokeBorder(.primary.opacity(0.10), lineWidth: 0.75)
        }
        .help(help)
    }

    /// One axis of the center. Option-click puts back what the section's Reset does: the
    /// Vertex form of the symmetry the planes have (`Fractal.defaultCentre`).
    /// `mark` is the vector's `SettingName` path; the tile is marked by its own axis
    /// (`marked(axis:of:)`), as `xyzTiles` marks its tiles.
    private func centreField(_ label: String, _ axis: WritableKeyPath<SIMD3<Double>, Double>,
                             mark: String, index: Int) -> some View {
        let centre: WritableKeyPath<SceneModel, SIMD3<Double>> = \.fractal.centre
        return scrubField(label, centre.appending(path: axis), range: Fractal.centreRange,
                   bar: SliderTravel(range: Fractal.centreRange),
                   defaultValue: state.scene.fractal.defaultCentre[keyPath: axis],
                   scrubPerPoint: Self.centrePerPoint, nudgeAmount: Self.centreNudge,
                   help: "The point every copy shrinks towards. Moving it makes the shape uneven and can change it completely. Does nothing at Scale 1 or at 0 iterations.")
            .marked(axis: index, of: mark)
    }

    /// Iterations: a whole number, named "Base shape" at 0.
    private var iterationsTile: ScrubField {
        var tile = wholeNumberField("Iterations", \.fractal.iterations, range: Fractal.iterationRange,
                                    help: "How many levels of ever smaller copies make up the fractal. More adds finer detail and takes longer to draw; 1 to 3 shows how the copies are arranged, 0 is the bare base shape.")
        tile.valueName = isBaseShapeOnly ? "Base shape" : nil
        return tile
    }
}
