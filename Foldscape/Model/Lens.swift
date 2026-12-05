import Foundation

/// The camera's lens: how wide it opens and where it focuses (thin-lens depth of field,
/// docs/math.md "Depth of field"). Part of the scene (saved with it, undoable), unlike the
/// camera's position.
///
/// Both values are relative, so the same settings give the same picture at any zoom: a
/// fractal has no natural size, and the camera's distance runs from 10⁻⁶ to 10⁴.
/// - `focus` is a multiple of the camera's distance to its orbit target: 1 keeps the target
///   sharp while orbiting, panning and dollying; 0.5 is halfway between camera and target.
/// - `aperture` is the lens's radius as a fraction of the focus distance. It sets the blur
///   angle: a point far behind the focus plane spreads over a disc 2 × aperture radians wide.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Lens: Codable, Equatable {
    /// 0 is a pinhole: everything sharp, exactly the picture without a lens.
    var aperture: Double = 0
    var focus: Double = 1

    static let apertureRange: ClosedRange<Double> = 0...0.5
    static let focusRange: ClosedRange<Double> = 0.001...1000

    /// Distance from the camera to the plane of sharp focus, for a camera `distance` from its target.
    func focusDistance(cameraDistance distance: Double) -> Double { focus * distance }

    /// Focuses `distance` ahead of a camera `cameraDistance` from its target (a double-click on
    /// the surface), as near as `focusRange` allows.
    mutating func setFocusDistance(_ distance: Double, cameraDistance: Double) {
        focus = (distance / cameraDistance).clamped(to: Self.focusRange)
    }

    /// The lens's radius in world units.
    func lensRadius(cameraDistance distance: Double) -> Double { aperture * focusDistance(cameraDistance: distance) }
}

// MARK: Loading

nonisolated extension Lens {
    /// A field missing from a saved file keeps its default: files from before step 8 open
    /// with a pinhole (aperture 0), so they look as they did.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Lens()
        aperture = try c.decodeIfPresent(Double.self, forKey: .aperture) ?? d.aperture
        focus = try c.decodeIfPresent(Double.self, forKey: .focus) ?? d.focus
    }

    func clamped() -> Lens {
        var lens = self
        lens.aperture = aperture.clamped(to: Self.apertureRange)
        lens.focus = focus.clamped(to: Self.focusRange)
        return lens
    }
}
