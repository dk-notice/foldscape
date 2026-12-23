import Foundation

/// A per-channel 5-point monotone cubic Hermite tone curve (Fritsch–Carlson) applied to screen
/// values (0…1) after the tone map and lift/gamma/gain grade.
///
/// Five fixed horizontal anchors (`0.0, 0.25, 0.5, 0.75, 1.0`: Blacks, Shadows, Midtones,
/// Highlights, Whites) keep timeline blending, undo, and control-channel access deterministic
/// without variable-length point lists. `all` applies to every channel equally, followed by
/// `red`, `green`, and `blue` on each channel. Every channel defaults to the identity line
/// (`0, 0.25, 0.5, 0.75, 1`), which leaves the picture bit-identical.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct ToneCurveSpline: Codable, Equatable, Sendable {
    struct Channel: Codable, Equatable, Sendable {
        var blacks = 0.0
        var shadows = 0.25
        var midtones = 0.5
        var highlights = 0.75
        var whites = 1.0

        static let range: ClosedRange<Double> = 0...1
        static let defaultPoints: [Double] = [0.0, 0.25, 0.5, 0.75, 1.0]

        var points: [Double] { [blacks, shadows, midtones, highlights, whites] }
        var isIdentity: Bool { self == Channel() }

        /// Evaluates the Fritsch–Carlson monotone cubic Hermite spline at `x` in `0…1`.
        /// Matches `evaluateSpline()` in `Present.metal`.
        func evaluate(_ x: Double) -> Double {
            if isIdentity { return x.clamped(to: 0...1) }
            let y = points
            let clamped = x.clamped(to: 0...1)
            if clamped <= 0 { return y[0].clamped(to: 0...1) }
            if clamped >= 1 { return y[4].clamped(to: 0...1) }

            // Uniform knot spacing h = 0.25 -> secant slopes d[i] = (y[i+1] - y[i]) / h.
            var d = [Double](repeating: 0, count: 4)
            for i in 0..<4 { d[i] = (y[i + 1] - y[i]) * 4.0 }

            var m = [Double](repeating: 0, count: 5)
            m[0] = d[0]
            m[4] = d[3]
            for i in 1..<4 {
                if d[i - 1] * d[i] <= 0 {
                    m[i] = 0
                } else {
                    m[i] = 0.5 * (d[i - 1] + d[i])
                }
            }

            // Fritsch–Carlson monotonicity constraint (prevents overshoot / ringing).
            for i in 0..<4 {
                if abs(d[i]) < 1e-6 {
                    m[i] = 0
                    m[i + 1] = 0
                } else {
                    let a = m[i] / d[i]
                    let b = m[i + 1] / d[i]
                    let s2 = a * a + b * b
                    if s2 > 9.0 {
                        let tau = 3.0 / s2.squareRoot()
                        m[i] = tau * a * d[i]
                        m[i + 1] = tau * b * d[i]
                    }
                }
            }

            let scaled = clamped * 4.0
            let seg = min(Int(scaled), 3)
            let t = scaled - Double(seg)
            let t2 = t * t
            let t3 = t2 * t
            let h00 = 2 * t3 - 3 * t2 + 1
            let h10 = t3 - 2 * t2 + t
            let h01 = -2 * t3 + 3 * t2
            let h11 = t3 - t2
            let result = h00 * y[seg] + h10 * 0.25 * m[seg] + h01 * y[seg + 1] + h11 * 0.25 * m[seg + 1]
            return result.clamped(to: 0...1)
        }
    }

    var all = Channel()
    var red = Channel()
    var green = Channel()
    var blue = Channel()

    var isIdentity: Bool { all.isIdentity && red.isIdentity && green.isIdentity && blue.isIdentity }
}

// MARK: Loading

nonisolated extension ToneCurveSpline.Channel {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ToneCurveSpline.Channel()
        blacks = try c.decodeIfPresent(Double.self, forKey: .blacks) ?? d.blacks
        shadows = try c.decodeIfPresent(Double.self, forKey: .shadows) ?? d.shadows
        midtones = try c.decodeIfPresent(Double.self, forKey: .midtones) ?? d.midtones
        highlights = try c.decodeIfPresent(Double.self, forKey: .highlights) ?? d.highlights
        whites = try c.decodeIfPresent(Double.self, forKey: .whites) ?? d.whites
    }

    func clamped() -> ToneCurveSpline.Channel {
        var channel = self
        channel.blacks = blacks.clamped(to: Self.range)
        channel.shadows = shadows.clamped(to: Self.range)
        channel.midtones = midtones.clamped(to: Self.range)
        channel.highlights = highlights.clamped(to: Self.range)
        channel.whites = whites.clamped(to: Self.range)
        return channel
    }
}

nonisolated extension ToneCurveSpline {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        all = try c.decodeIfPresent(Channel.self, forKey: .all) ?? Channel()
        red = try c.decodeIfPresent(Channel.self, forKey: .red) ?? Channel()
        green = try c.decodeIfPresent(Channel.self, forKey: .green) ?? Channel()
        blue = try c.decodeIfPresent(Channel.self, forKey: .blue) ?? Channel()
    }

    func clamped() -> ToneCurveSpline {
        var curve = self
        curve.all = all.clamped()
        curve.red = red.clamped()
        curve.green = green.clamped()
        curve.blue = blue.clamped()
        return curve
    }
}
