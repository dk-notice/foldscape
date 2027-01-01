import Foundation
import simd

/// The four tone curves as the present pass applies them (`toneCurve()` in Present.metal),
/// written again here so the Meter (`ExposureMeter`) can ask which light a curve shows at a
/// given brightness without a frame on the GPU. Linear light of any brightness in, linear
/// screen light 0…1 out. The shader's are the ones that draw; `ExposureMeterTests` holds these
/// to them. Sources: the comments in Present.metal.
nonisolated extension Post.ToneMap {
    func curve(_ light: SIMD3<Double>) -> SIMD3<Double> {
        let x = simd_max(light, SIMD3(repeating: 0))
        switch self {
        case .aces: return Self.saturate((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14))
        case .agx: return Self.agx(x)
        case .filmic: return Self.saturate(Self.hable(2 * x) / Self.hable(SIMD3(repeating: 11.2)))
        case .uchimura: return Self.uchimura(x)
        }
    }

    /// The screen light the curve gives grey light of this brightness.
    func curve(grey: Double) -> Double { curve(SIMD3(repeating: grey)).x }

    /// The brightness of grey light the curve shows at `screenLight` (linear, below the
    /// curve's top), found by halving: every curve rises with its light.
    func greyLight(shownAt screenLight: Double) -> Double {
        var low = -20.0, high = 10.0  // in stops: a millionth to a thousand
        for _ in 0..<50 {
            let middle = (low + high) / 2
            if curve(grey: exp2(middle)) < screenLight { low = middle } else { high = middle }
        }
        return exp2((low + high) / 2)
    }

    private static func saturate(_ x: SIMD3<Double>) -> SIMD3<Double> {
        simd_clamp(x, SIMD3(repeating: 0), SIMD3(repeating: 1))
    }

    private static func agx(_ x: SIMD3<Double>) -> SIMD3<Double> {
        let inset = simd_double3x3(columns: (
            SIMD3(0.842479062253094, 0.0423282422610123, 0.0423756549057051),
            SIMD3(0.0784335999999992, 0.878468636469772, 0.0784336),
            SIMD3(0.0792237451477643, 0.0791661274605434, 0.879142973793104)))
        let outset = simd_double3x3(columns: (
            SIMD3(1.19687900512017, -0.0528968517574562, -0.0529716355144438),
            SIMD3(-0.0980208811401368, 1.15190312990417, -0.0980434501171241),
            SIMD3(-0.0990297440797205, -0.0989611768448433, 1.15107367264116)))
        let minEV = -12.47393, maxEV = 4.026069
        let squeezed = inset * simd_max(x, SIMD3(repeating: 1e-10))
        var v = SIMD3(log2(squeezed.x), log2(squeezed.y), log2(squeezed.z))
        v = (simd_clamp(v, SIMD3(repeating: minEV), SIMD3(repeating: maxEV)) - minEV) / (maxEV - minEV)
        let v2 = v * v, v4 = v2 * v2
        let sCurve: SIMD3<Double> = 15.5 * v4 * v2 - 40.14 * v4 * v + 31.96 * v4
        v = sCurve - 6.868 * v2 * v + 0.4298 * v2 + 0.1191 * v - 0.00232
        let shown = saturate(outset * v)
        return SIMD3(pow(shown.x, 2.2), pow(shown.y, 2.2), pow(shown.z, 2.2))
    }

    private static func hable(_ x: SIMD3<Double>) -> SIMD3<Double> {
        let a = 0.15, b = 0.50, c = 0.10, d = 0.20, e = 0.02, f = 0.30
        return (x * (a * x + c * b) + d * e) / (x * (a * x + b) + d * f) - e / f
    }

    private static func uchimura(_ x: SIMD3<Double>) -> SIMD3<Double> {
        let P = 1.0, a = 1.0, m = 0.22, l = 0.4, c = 1.33, b = 0.0
        let l0 = ((P - m) * l) / a
        let S0 = m + l0, S1 = m + a * l0
        let C2 = (a * P) / (P - S1)
        let CP = -C2 / P
        func one(_ x: Double) -> Double {
            let t = min(max(x / m, 0), 1)
            let w0 = 1 - t * t * (3 - 2 * t)  // 1 − smoothstep(0, m, x)
            let w2 = x >= m + l0 ? 1.0 : 0.0
            let w1 = 1 - w0 - w2
            let toe = m * pow(x / m, c) + b
            let line = m + a * (x - m)
            let shoulder = P - (P - S1) * exp(min(max(CP * (x - S0), -60), 0))
            return min(max(toe * w0 + line * w1 + shoulder * w2, 0), 1)
        }
        return SIMD3(one(x.x), one(x.y), one(x.z))
    }
}
