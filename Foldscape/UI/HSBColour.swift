import Foundation

/// A colour as hue, saturation and brightness: the three sliders of a `ColourSwatch`.
///
/// The model keeps colours in linear light (what the lighting maths needs), but sliders work
/// in screen (sRGB-encoded) values, where equal slider steps look like equal changes: in
/// linear values the dark half of the brightness slider would be crammed into its first fifth.
/// Every component is 0…1 (hue as a fraction of the colour wheel), so the colour it gives
/// never reflects more than all the light.
nonisolated struct HSBColour: Equatable {
    var hue: Double
    var saturation: Double
    var brightness: Double

    /// From a linear-light colour. A grey has no hue: it comes out as 0.
    init(linear: SIMD3<Double>) {
        let c = linear.clampedComponents(to: 0...1)
        let r = Self.encode(c.x), g = Self.encode(c.y), b = Self.encode(c.z)
        let high = max(r, g, b), low = min(r, g, b), spread = high - low
        brightness = high
        saturation = high > 0 ? spread / high : 0
        guard spread > 0 else { hue = 0; return }
        // Which sixth of the wheel, by which channel is largest (the standard RGB → HSV).
        var h: Double
        if high == r { h = (g - b) / spread } else if high == g { h = 2 + (b - r) / spread } else { h = 4 + (r - g) / spread }
        h /= 6
        hue = h < 0 ? h + 1 : h
    }

    init(hue: Double, saturation: Double, brightness: Double) {
        self.hue = hue
        self.saturation = saturation
        self.brightness = brightness
    }

    /// Back to linear light, for the model.
    var linear: SIMD3<Double> {
        let h = (hue - floor(hue)) * 6, s = saturation.clamped(to: 0...1), v = brightness.clamped(to: 0...1)
        // Each channel: full brightness, pulled down towards v·(1 − s) as its distance on
        // the wheel from the hue grows (a branch-free form of the standard HSV → RGB).
        func channel(_ n: Double) -> Double {
            let k = (n + h).truncatingRemainder(dividingBy: 6)
            return v - v * s * max(0, min(k, 4 - k, 1))
        }
        return SIMD3(Self.decode(channel(5)), Self.decode(channel(3)), Self.decode(channel(1)))
    }

    // MARK: Color wheel (`ColourWheel`)

    /// Where this color sits on the wheel, in units of its radius from the centre: hue is the angle
    /// clockwise from the right (screen coordinates, y down), saturation the distance.
    var wheelPoint: SIMD2<Double> {
        let angle = hue * 2 * .pi
        return SIMD2(cos(angle), sin(angle)) * saturation.clamped(to: 0...1)
    }

    /// Takes hue and saturation from a point on the wheel (`wheelPoint`'s units); brightness stays.
    /// Outside the circle counts as its edge. At the very centre (a grey) the hue is kept, so
    /// dragging through the middle doesn't turn the color red.
    mutating func setWheelPoint(_ point: SIMD2<Double>) {
        let distance = (point.x * point.x + point.y * point.y).squareRoot()
        saturation = min(distance, 1)
        guard distance > 1e-6 else { return }
        let angle = atan2(point.y, point.x) / (2 * .pi)
        hue = angle < 0 ? angle + 1 : angle
    }

    /// The sRGB transfer function, linear → screen value (IEC 61966-2-1).
    static func encode(_ x: Double) -> Double {
        x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055
    }

    /// Screen value → linear.
    static func decode(_ x: Double) -> Double {
        x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
    }
}
