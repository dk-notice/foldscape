import simd

/// Turning three angles into a rotation and back. The angles are degrees about x, y and z,
/// applied z first, then y, then x (the matrix is Rx · Ry · Rz): the convention of the fractal's
/// transforms (`FractalTransform`) and its placement (`Placement`). Each axis rotation is
/// anticlockwise looking down that axis towards the origin.
nonisolated enum Rotation {
    static func matrix(degrees angles: SIMD3<Double>) -> simd_double3x3 {
        let r = angles * .pi / 180
        let (cx, sx) = (cos(r.x), sin(r.x))
        let (cy, sy) = (cos(r.y), sin(r.y))
        let (cz, sz) = (cos(r.z), sin(r.z))
        // simd matrices are built from columns.
        let aboutX = simd_double3x3(columns: ([1, 0, 0], [0, cx, sx], [0, -sx, cx]))
        let aboutY = simd_double3x3(columns: ([cy, 0, -sy], [0, 1, 0], [sy, 0, cy]))
        let aboutZ = simd_double3x3(columns: ([cz, sz, 0], [-sz, cz, 0], [0, 0, 1]))
        return aboutX * aboutY * aboutZ
    }

    /// The angles of a rotation matrix, each in −180…180 (y in −90…90). Written out, Rx · Ry · Rz
    /// has sin y in row 0, column 2; −sin x cos y and cos x cos y below it; cos y cos z and
    /// −cos y sin z along row 0. When y is ±90° only x + z (or x − z) shows, so z is taken as 0.
    static func degrees(of m: simd_double3x3) -> SIMD3<Double> {
        // simd indexes [column][row]: m[2][0] is row 0, column 2.
        let sinY = min(max(m[2][0], -1), 1)
        let y = asin(sinY)
        let x: Double, z: Double
        if abs(sinY) < 1 - 1e-9 {
            x = atan2(-m[2][1], m[2][2])
            z = atan2(-m[1][0], m[0][0])
        } else {
            // With z = 0, rows 1 and 2 of column 1 are cos x and sin x.
            x = atan2(m[1][2], m[1][1])
            z = 0
        }
        return SIMD3(x, y, z) * 180 / .pi
    }

    static func quaternion(degrees angles: SIMD3<Double>) -> simd_quatd {
        simd_quatd(matrix(degrees: angles))
    }

    static func degrees(of q: simd_quatd) -> SIMD3<Double> {
        degrees(of: simd_double3x3(q.normalized))
    }

    /// How far the shape turns about the world's up axis (degrees) going from angles `a` to `b`
    /// the way a blend does (`Placement.blend`, the shortest way round): measured on the blend's
    /// halfway point, so an exact half turn, which could go either way, counts the way the blend
    /// really goes. Only the turn about up is counted (the twist of a swing–twist split).
    static func upTurn(from a: SIMD3<Double>, to b: SIMD3<Double>) -> Double {
        guard a != b else { return 0 }
        let qa = quaternion(degrees: a)
        let half = simd_slerp(qa, quaternion(degrees: b), 0.5) * qa.inverse
        let halfAngle = 2 * atan2(half.imag.y, half.real) * 180 / .pi
        return 2 * remainder(halfAngle, 360)
    }
}
