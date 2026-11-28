import simd

/// One mirror of the kaleidoscope: a plane through the origin, given by the unit vector it
/// faces. Each iteration reflects points behind the plane to its front (docs/math.md, "A fold").
///
/// Stored as the vector itself, not as angles, so the default planes are exact (an axis fold
/// is exactly (1, 0, 0), where cos 90° would leave a stray 6·10⁻¹⁷) and saved files read plainly.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct FoldPlane: Codable, Equatable {
    /// Unit length. `normalized()` repairs anything else (a typed or loaded vector).
    var normal: SIMD3<Double>

    init(normal: SIMD3<Double>) { self.normal = normal }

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

    /// The plane added by Add Plane: facing (−1, 1, 1). After the default six folds every
    /// point has x ≥ y ≥ z ≥ 0, so a plane facing (1, 1, 1) never has anything behind it and
    /// would change nothing; this one cuts through that wedge, so adding it visibly does something.
    static let added = FoldPlane(normal: SIMD3<Double>(-1, 1, 1) / 3.0.squareRoot())

    // MARK: Direction as two angles (what the inspector edits)
    //
    // The same convention as the camera's yaw and pitch (docs/math.md, "The camera"):
    //   normal = (cos elevation · sin azimuth,  sin elevation,  cos elevation · cos azimuth)
    // so azimuth 0 faces +z, azimuth 90° faces +x, elevation 90° faces +y. Degrees.

    static let azimuthRange: ClosedRange<Double> = -180...180
    static let elevationRange: ClosedRange<Double> = -90...90

    init(azimuth: Double, elevation: Double) {
        let a = azimuth * .pi / 180, e = elevation * .pi / 180
        let raw = SIMD3(cos(e) * sin(a), sin(e), cos(e) * cos(a))
        // cos 90° is 6·10⁻¹⁷, not 0: snap such crumbs so "facing +x" is exactly (1, 0, 0).
        normal = SIMD3(raw.x.snappedToZero, raw.y.snappedToZero, raw.z.snappedToZero)
    }

    /// Straight up or down (elevation ±90°) every azimuth is the same plane; this reads 0 there.
    var azimuth: Double {
        get { atan2(normal.x, normal.z) * 180 / .pi }
        set { self = FoldPlane(azimuth: newValue, elevation: elevation) }
    }

    var elevation: Double {
        get { asin(normal.y.clamped(to: -1...1)) * 180 / .pi }
        set { self = FoldPlane(azimuth: azimuth, elevation: newValue) }
    }

    /// The same plane with its normal rescaled to length 1; a zero or broken vector becomes +x.
    func normalized() -> FoldPlane {
        let length = simd_length(normal)
        guard length.isFinite, length > 1e-9 else { return FoldPlane(normal: [1, 0, 0]) }
        return FoldPlane(normal: normal / length)
    }
}

private nonisolated extension Double {
    /// Rounding crumbs from cos and sin (below 10⁻¹²) as exact zero.
    var snappedToZero: Double { abs(self) < 1e-12 ? 0 : self }
}
