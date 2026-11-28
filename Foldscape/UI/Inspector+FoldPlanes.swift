import SwiftUI

/// The fold planes: one group per plane (its direction as two angles, and a remove button),
/// then Add Plane. The count stays within `Fractal.planeCountRange`. Order matters (each fold
/// sees the previous one's result), and new planes go at the end.
extension Inspector {
    var foldPlanesSection: some View {
        Section(isExpanded: $showsFoldPlanes) {
            let planes = state.scene.fractal.planes
            ForEach(planes.indices, id: \.self) { index in
                planeRows(index)
            }
            Button("Add Plane", systemImage: "plus") { addPlane() }
                .disabled(planes.count >= Fractal.planeCountRange.upperBound)
        } header: {
            header("Fold Planes") {
                var fractal = state.scene.fractal
                fractal.planes = Fractal().planes
                state.setFractal(fractal, actionName: "Reset Fold Planes")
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
