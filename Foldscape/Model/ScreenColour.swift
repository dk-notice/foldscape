import Foundation

/// Screen (sRGB-encoded) values ↔ linear light, the sRGB transfer function (IEC 61966-2-1).
///
/// The model stores colours as linear light, what the lighting maths needs. People judge and
/// pick colours as they look on screen, so default colours are written as screen values and
/// converted with `linear(_:)`: writing a screen colour straight into a linear field makes it
/// look far paler (screen terracotta 0.70, 0.25, 0.14 used as linear shows as salmon, step 13a).
nonisolated enum ScreenColour {
    /// Linear → screen value.
    static func encode(_ x: Double) -> Double {
        x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055
    }

    /// Screen value → linear.
    static func decode(_ x: Double) -> Double {
        x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
    }

    /// The linear-light colour that shows on screen as `screen`.
    static func linear(_ screen: SIMD3<Double>) -> SIMD3<Double> {
        SIMD3(decode(screen.x), decode(screen.y), decode(screen.z))
    }
}
