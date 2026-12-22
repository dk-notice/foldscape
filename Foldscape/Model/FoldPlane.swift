import simd

/// One mirror of the kaleidoscope: a plane given by the unit vector it faces and its signed
/// distance (`offset`) from the origin. Each iteration reflects points behind the plane
/// (`dot(p, normal) < offset`) to its front (docs/math.md, "A fold").
///
/// Stored as the vector itself, not as angles, so the default planes are exact (an axis fold
/// is exactly (1, 0, 0), where cos 90° would leave a stray 6·10⁻¹⁷) and saved files read plainly.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct FoldPlane: Codable, Equatable {
    /// Unit length. `normalized()` repairs anything else (a typed or loaded vector).
    var normal: SIMD3<Double>
    /// Signed distance along `normal` from the origin (`dot(p, normal) = offset`). 0 passes
    /// through the origin; positive slides the mirror forward, negative slides it back.
    var offset: Double = 0
    /// Which entry of the material's per-plane lists (color, emission, finish) this plane shows;
    /// nil is its own place in the plane list. Only a blend sets it: `Fractal.blendPlanes` pairs
    /// planes by direction, so a blended plane can sit at another place than the plane it came
    /// from, and would otherwise change color there (`Material.withPlaneLists(orderedFor:)`).
    var colourSlot: Int? = nil

    init(normal: SIMD3<Double>, offset: Double = 0, colourSlot: Int? = nil) {
        self.normal = normal
        self.offset = offset
        self.colourSlot = colourSlot
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        normal = try c.decode(SIMD3<Double>.self, forKey: .normal)
        offset = try c.decodeIfPresent(Double.self, forKey: .offset) ?? 0
        colourSlot = try c.decodeIfPresent(Int.self, forKey: .colourSlot)
    }

    private static let diagonal = (0.5 as Double).squareRoot()  // 1/√2

    /// The reference shader's six folds: `abs(p)` (the three axis planes) and its three
    /// diagonal planes. Together they fold space into one wedge of the cube's symmetry.
    static let mengerStyle: [FoldPlane] = [
        FoldPlane(normal: [1, 0, 0]),
        FoldPlane(normal: [0, 1, 0]),
        FoldPlane(normal: [0, 0, 1]),
        FoldPlane(normal: [diagonal, -diagonal, 0]),
        FoldPlane(normal: [diagonal, 0, -diagonal]),
        FoldPlane(normal: [0, diagonal, -diagonal]),
    ]

    /// The plane added by Add Plane: facing (−1, 1, 1). After the octahedral six folds every
    /// point has x ≥ y ≥ z ≥ 0, so a plane facing (1, 1, 1) never has anything behind it and
    /// would change nothing; this one cuts through that wedge, so adding it visibly does something.
    static let added = FoldPlane(normal: SIMD3<Double>(-1, 1, 1) / 3.0.squareRoot())

    // MARK: Direction as two angles (what the inspector edits)
    //
    // The same convention as the camera's yaw and pitch: `SIMD3(azimuth:elevation:)`. Degrees.

    static let azimuthRange: ClosedRange<Double> = -180...180
    static let elevationRange: ClosedRange<Double> = -90...90
    /// Signed mirror distance from the origin: matches `Fractal.centreRange` and shift limits.
    static let offsetRange: ClosedRange<Double> = -2...2

    init(azimuth: Double, elevation: Double, offset: Double = 0) {
        // No snapping of crumbs like cos 90° = 6·10⁻¹⁷: at elevation ±90° those crumbs are
        // what keeps the azimuth, so dragging elevation to the pole and back doesn't lose it.
        // (The default planes are stored as exact vectors, so they stay exact.)
        normal = SIMD3(azimuth: azimuth, elevation: elevation)
        self.offset = offset
    }

    /// Straight up or down (elevation ±90°) every azimuth is the same plane; it reads back
    /// the azimuth the plane was given (or 0 for an exact (0, ±1, 0)).
    var azimuth: Double {
        get { normal.azimuth }
        set { normal = SIMD3(azimuth: newValue, elevation: elevation) }
    }

    var elevation: Double {
        get { normal.elevation }
        set { normal = SIMD3(azimuth: azimuth, elevation: newValue) }
    }

    /// The same plane with its normal rescaled to length 1 and its offset clamped to `offsetRange`
    /// (and its color slot to the lists' length); a zero or broken vector becomes +x.
    func normalized() -> FoldPlane {
        let length = simd_length(normal)
        var plane = self
        plane.normal = length.isFinite && length > 1e-9 ? normal / length : [1, 0, 0]
        plane.offset = offset.clamped(to: Self.offsetRange)
        plane.colourSlot = colourSlot?.clamped(to: 0...(Material.planeColourCount - 1))
        return plane
    }
}
