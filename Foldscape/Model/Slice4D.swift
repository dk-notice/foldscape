import Foundation
import simd

/// Optional 4D KIFS extension and 3D slice controls (`Fractal.slice4D`, step 55).
///
/// When enabled, the KIFS fold stack runs in 4D `(x, y, z, w)` with two 4D mirror planes (`w >= 0`
/// and `p·u >= w`, where `u = normalize(centre)`), scaling about `(centre, centreW)` and extruding
/// the base shape along `w`. The rendered 3D space is a 3D hyperplane slice offset by `sliceW` and
/// optionally rotated through the `xw`, `yw`, `zw` 4D planes, while `foldAngle` rotates inside the
/// 4D `(u, w)` symmetry wedge to unfold the fractal radially inside-out without losing 3D symmetry.
///
/// Off by default so 3D scenes stay bit-identical and compile without 4D code.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Slice4D: Codable, Equatable {
    /// Turns 4D KIFS iteration and slicing on. Off leaves the fractal purely 3D.
    var isEnabled = false
    /// Share of 4D vs 3D strictly during a 3D ↔ 4D crossfade (`0 < blendAmount < 1`), left by
    /// `Slice4D.blend` or Keep Mix. `nil` means full 4D when `isEnabled` is true (or pure 3D
    /// when `isEnabled` is false), so ordinary scenes and presets omit it.
    var blendAmount: Double? = nil
    /// Symmetric 4D fold rotation angle in the `(u, w)` plane (degrees). Animating 0° → 360°
    /// unfolds the fractal continuously inside-out while keeping full 3D Platonic symmetry.
    var foldAngle: Double = 0
    /// Signed offset of the 3D slice hyperplane along the 4th coordinate `w`.
    var sliceW: Double = 0
    /// 4th coordinate of the KIFS scaling center `(centre.x, centre.y, centre.z, centreW)`.
    /// Defaults to 0.5 so turning 4D on immediately gives the 4D fractal solid thickness along `w`.
    var centreW: Double = 0.5
    /// 4D slice hyperplane rotation angles (degrees) in the XW, YW and ZW planes, applied
    /// `R_zw * R_yw * R_xw` before iterating.
    var xw: Double = 0
    var yw: Double = 0
    var zw: Double = 0

    /// Wide typing range allows multi-loop Timeline animations (e.g. 0° → 720°) without wrapping.
    static let angleRange: ClosedRange<Double> = -3600...3600
    static let sliceWRange: ClosedRange<Double> = -4...4
    /// Non-negative because the `w >= 0` mirror folds every point into the positive w half-space:
    /// negative values push points outward every iteration and empty the slice.
    static let centreWRange: ClosedRange<Double> = 0...2

    /// Effective 4D crossfade weight in `0...1`: `0` when off, `1` for ordinary 4D scenes, or
    /// `blendAmount` while crossfading between a 3D end and a 4D end.
    var effectiveBlend: Double {
        guard isEnabled else { return 0 }
        return (blendAmount ?? 1).clamped(to: 0...1)
    }

    /// Unit 3D symmetry axis along `centre` used for the 4D diagonal mirror `(u, -1)/√2` and the
    /// symmetric `(u, w)` unfold plane. Falls back to `+z` when `centre` is near the origin.
    static func foldAxis(for centre: SIMD3<Double>) -> SIMD3<Double> {
        let length = simd_length(centre)
        return length > 1e-6 ? centre / length : SIMD3(0, 0, 1)
    }

    /// Exact orthogonal 4×4 rotation matrix (`R_zw * R_yw * R_xw`) taking `(x, y, z, sliceW)` into
    /// the 4D fractal. Returns exact identity when all three angles are 0.
    var sliceRotationMatrix: simd_double4x4 {
        if xw == 0, yw == 0, zw == 0 { return matrix_identity_double4x4 }
        return Self.planeRotation(axis: 2, degrees: zw)
            * Self.planeRotation(axis: 1, degrees: yw)
            * Self.planeRotation(axis: 0, degrees: xw)
    }

    /// Planar 4D rotation in the `(axis, w)` plane (axis 0 = x, 1 = y, 2 = z).
    /// Multiples of 360° return exact identity so 0° → 360° video loops start and end bit-identical.
    private static func planeRotation(axis: Int, degrees: Double) -> simd_double4x4 {
        let reduced = degrees.truncatingRemainder(dividingBy: 360)
        guard reduced != 0 else { return matrix_identity_double4x4 }
        let radians = reduced * .pi / 180
        let c = cos(radians), s = sin(radians)
        var m = matrix_identity_double4x4
        m[axis][axis] = c
        m[axis][3] = s
        m[3][axis] = -s
        m[3][3] = c
        return m
    }
}

// MARK: Loading

nonisolated extension Slice4D {
    /// Missing fields keep their defaults, so older files open cleanly with 4D off.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Slice4D()
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? d.isEnabled
        blendAmount = try c.decodeIfPresent(Double.self, forKey: .blendAmount)
        foldAngle = try c.decodeIfPresent(Double.self, forKey: .foldAngle) ?? d.foldAngle
        sliceW = try c.decodeIfPresent(Double.self, forKey: .sliceW) ?? d.sliceW
        centreW = try c.decodeIfPresent(Double.self, forKey: .centreW) ?? d.centreW
        xw = try c.decodeIfPresent(Double.self, forKey: .xw) ?? d.xw
        yw = try c.decodeIfPresent(Double.self, forKey: .yw) ?? d.yw
        zw = try c.decodeIfPresent(Double.self, forKey: .zw) ?? d.zw
    }

    func clamped() -> Slice4D {
        var copy = self
        copy.foldAngle = foldAngle.isFinite ? foldAngle.clamped(to: Self.angleRange) : 0
        copy.sliceW = sliceW.isFinite ? sliceW.clamped(to: Self.sliceWRange) : 0
        copy.centreW = centreW.isFinite ? centreW.clamped(to: Self.centreWRange) : 0.5
        copy.xw = xw.isFinite ? xw.clamped(to: Self.angleRange) : 0
        copy.yw = yw.isFinite ? yw.clamped(to: Self.angleRange) : 0
        copy.zw = zw.isFinite ? zw.clamped(to: Self.angleRange) : 0
        if !copy.isEnabled {
            copy.blendAmount = nil
        } else if let amount = blendAmount {
            if !amount.isFinite || amount >= 1 {
                copy.blendAmount = nil
            } else if amount <= 0 {
                copy.isEnabled = false
                copy.blendAmount = nil
            } else {
                copy.blendAmount = amount
            }
        }
        return copy
    }
}
