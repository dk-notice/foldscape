import Foundation

/// Colour grading by lift, gamma and gain (docs/math.md, "Post"), the three-way corrector of
/// video grading, on screen values (0 black … 1 white) after the tone curve:
///   out = (gain · (x + lift · (1 − x)))^(1 / gamma)
/// - lift moves the shadows (black rises to `lift`, white stays),
/// - gamma bends the midtones (above 1 brighter),
/// - gain scales everything, so mostly the highlights.
/// `all` applies to every channel, then each colour's own settings on top: lifts add,
/// gammas and gains multiply. Every setting at its default leaves the picture as it is.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Grade: Codable, Equatable {
    struct Channel: Codable, Equatable {
        var lift = 0.0
        var gamma = 1.0
        var gain = 1.0

        static let liftRange: ClosedRange<Double> = -0.5...0.5
        static let gammaRange: ClosedRange<Double> = 0.2...5
        static let gainRange: ClosedRange<Double> = 0...4
    }

    var all = Channel()
    var red = Channel()
    var green = Channel()
    var blue = Channel()

    /// The settings each of red, green and blue ends up with.
    var lift: SIMD3<Double> { all.lift + SIMD3(red.lift, green.lift, blue.lift) }
    var gamma: SIMD3<Double> { all.gamma * SIMD3(red.gamma, green.gamma, blue.gamma) }
    var gain: SIMD3<Double> { all.gain * SIMD3(red.gain, green.gain, blue.gain) }
}

// MARK: Loading

nonisolated extension Grade.Channel {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Grade.Channel()
        lift = try c.decodeIfPresent(Double.self, forKey: .lift) ?? d.lift
        gamma = try c.decodeIfPresent(Double.self, forKey: .gamma) ?? d.gamma
        gain = try c.decodeIfPresent(Double.self, forKey: .gain) ?? d.gain
    }

    func clamped() -> Grade.Channel {
        var channel = self
        channel.lift = lift.clamped(to: Self.liftRange)
        channel.gamma = gamma.clamped(to: Self.gammaRange)
        channel.gain = gain.clamped(to: Self.gainRange)
        return channel
    }
}

nonisolated extension Grade {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        all = try c.decodeIfPresent(Channel.self, forKey: .all) ?? Channel()
        red = try c.decodeIfPresent(Channel.self, forKey: .red) ?? Channel()
        green = try c.decodeIfPresent(Channel.self, forKey: .green) ?? Channel()
        blue = try c.decodeIfPresent(Channel.self, forKey: .blue) ?? Channel()
    }

    func clamped() -> Grade {
        var grade = self
        grade.all = all.clamped()
        grade.red = red.clamped()
        grade.green = green.clamped()
        grade.blue = blue.clamped()
        return grade
    }
}
