import Foundation

/// A normalized cubic Bézier timing handle `(dx, dy)` in `0...1` on a timeline key (`Track.Key`),
/// matching CSS `cubic-bezier(x1, y1, x2, y2)` and After Effects / Blender timing curves.
///
/// On a segment from key `A` (at normalized `(0, 0)`) to key `B` (at normalized `(1, 1)`):
/// - `A.outHandle` places control point `P1 = (dx, dy)` moving forward from `(0, 0)`.
/// - `B.inHandle` places control point `P2 = (1 - dx, 1 - dy)` moving backward from `(1, 1)`.
///
/// Keeping both coordinates inside `0...1` guarantees `x(s)` is strictly monotonic (a unique
/// solution for every time `u ∈ 0...1`) and `t = y(s) ∈ 0...1`, so `Blend.swift`'s whole-track
/// rules stay untouched and every blended scene remains safely clamped.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct CurveHandle: Codable, Equatable, Sendable {
    /// Horizontal reach across the segment (`0` = at the key, `1` = across the whole segment).
    var dx: Double
    /// Vertical reach across the segment's progress (`0` = flat/zero slope, `dx` = linear speed).
    var dy: Double

    static let range: ClosedRange<Double> = 0...1
    static let defaultReach: Double = 1.0 / 3.0

    /// Linear tangent (constant speed, slope = 1).
    static let steady = CurveHandle(dx: defaultReach, dy: defaultReach)
    /// Horizontal tangent (zero velocity at the key).
    static let ease = CurveHandle(dx: defaultReach, dy: 0)

    init(dx: Double, dy: Double) {
        self.dx = dx
        self.dy = dy
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dx = try c.decodeIfPresent(Double.self, forKey: .dx) ?? Self.defaultReach
        dy = try c.decodeIfPresent(Double.self, forKey: .dy) ?? 0
    }

    func clamped() -> CurveHandle {
        CurveHandle(
            dx: dx.isFinite ? dx.clamped(to: Self.range) : Self.defaultReach,
            dy: dy.isFinite ? dy.clamped(to: Self.range) : 0
        )
    }

    /// Default outgoing handle equivalent to a standard `Timeline.Easing`.
    static func defaultOut(for easing: Timeline.Easing) -> CurveHandle {
        easing == .ease ? .ease : .steady
    }

    /// Default incoming handle equivalent to a standard `Timeline.Easing`.
    static func defaultIn(for easing: Timeline.Easing) -> CurveHandle {
        easing == .ease ? .ease : .steady
    }

    /// Evaluates the cubic Bézier timing curve from `(0, 0)` to `(1, 1)` with control points
    /// `P1 = (outHandle.dx, outHandle.dy)` and `P2 = (1 - inHandle.dx, 1 - inHandle.dy)` at
    /// normalized segment time `u ∈ 0...1`. Returns normalized blend progress `t ∈ 0...1`.
    static func evaluate(u: Double, outHandle: CurveHandle, inHandle: CurveHandle) -> Double {
        let u = u.clamped(to: 0...1)
        if u <= 0 { return 0 }
        if u >= 1 { return 1 }

        let p1 = outHandle.clamped()
        let p2In = inHandle.clamped()
        let x1 = p1.dx, y1 = p1.dy
        let x2 = 1 - p2In.dx, y2 = 1 - p2In.dy

        // Straight diagonal: x(s) == y(s) for all s.
        if abs(x1 - y1) < 1e-12 && abs(x2 - y2) < 1e-12 { return u }

        // Cubic Bernstein polynomial coefficients for B(0) = 0, B(1) = 1:
        // B(s) = ((a * s + b) * s + c) * s
        let ax = 3 * x1 - 3 * x2 + 1
        let bx = 3 * x2 - 6 * x1
        let cx = 3 * x1

        // Solve x(s) = u on [0, 1] using safeguarded Newton-Raphson + bisection.
        var lo = 0.0, hi = 1.0
        var s = u
        for _ in 0..<36 {
            let x = ((ax * s + bx) * s + cx) * s
            let err = x - u
            if abs(err) < 1e-11 { break }
            if err < 0 { lo = s } else { hi = s }
            let deriv = (3 * ax * s + 2 * bx) * s + cx
            if deriv > 1e-9 {
                let candidate = s - err / deriv
                if candidate > lo && candidate < hi {
                    s = candidate
                    continue
                }
            }
            s = 0.5 * (lo + hi)
        }

        let ay = 3 * y1 - 3 * y2 + 1
        let by = 3 * y2 - 6 * y1
        let cy = 3 * y1
        let y = ((ay * s + by) * s + cy) * s
        return y.clamped(to: 0...1)
    }
}
