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

    /// The same plane with its normal rescaled to length 1; a zero or broken vector becomes +x.
    func normalized() -> FoldPlane {
        let length = simd_length(normal)
        guard length.isFinite, length > 1e-9 else { return FoldPlane(normal: [1, 0, 0]) }
        return FoldPlane(normal: normal / length)
    }
}
