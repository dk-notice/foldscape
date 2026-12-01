import Foundation

/// The light: a sun with an angular size, a sky, and how many times light may bounce.
/// Part of the scene (saved with it, undoable), like the fractal.
///
/// The sun's place, size and brightness and the sky's brightness are the reference's
/// (reference/shadertoy/kifs_pt_bufferA.glsl). Its warm colours are `Colours.warm`. The default
/// is `Colours.cool` (owner chose, step 17b, with the default gradient); step 13a's was
/// `Colours.neutral`, under which blues and greens keep their hue. Angles are in degrees, with the camera's and the fold
/// planes' convention: azimuth 0 faces +z, 90° faces +x; elevation 90° is straight up.
/// Colours are linear light, 0…1 per channel; brightness is a separate multiplier.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Lighting: Codable, Equatable {
    /// Where the sun is. The reference's (0.75, 0.32, −0.55): low (19°) and to the back right.
    var sunAzimuth = Lighting.referenceSunAzimuth
    var sunElevation = Lighting.referenceSunElevation
    /// The sun's apparent diameter. Bigger means softer shadow edges (the real sun is 0.53°;
    /// the reference's 4.6° is a hazy sun). 0 is a point: perfectly hard shadows.
    var sunSize = 2 * atan(0.04) * 180 / .pi
    /// How strongly the sun lights a surface facing it. Doesn't change with the sun's size,
    /// so resizing only softens the shadows.
    var sunBrightness = 2.6
    var sunColour = Colours.cool.sun
    var skyBrightness = 0.55
    /// The sky fades from `skyHorizon` (at and below the horizon) to `skyZenith` overhead.
    var skyHorizon = Colours.cool.skyHorizon
    var skyZenith = Colours.cool.skyZenith
    /// How many surfaces a light path may touch: 1 is direct light only, 2 adds light
    /// reflected once off other surfaces (crevices brighten and pick up colour), and so on.
    var bounces = 3

    static let sunAzimuthRange: ClosedRange<Double> = -180...180
    static let sunElevationRange: ClosedRange<Double> = -90...90
    static let sunSizeRange: ClosedRange<Double> = 0...45
    static let sunBrightnessRange: ClosedRange<Double> = 0...20
    static let skyBrightnessRange: ClosedRange<Double> = 0...10
    /// A plain setting with a fixed maximum loop in the shader, not a function constant
    /// (CLAUDE.md rule; measured in step 5). The 8 must match `MaxBounces` in SharedTypes.h.
    static let bounceRange: ClosedRange<Int> = 1...8
    static let colourRange: ClosedRange<Double> = 0...1

    private static let referenceSunDirection = SIMD3<Double>(0.75, 0.32, -0.55)
    static let referenceSunAzimuth = atan2(referenceSunDirection.x, referenceSunDirection.z) * 180 / .pi
    static let referenceSunElevation = asin(referenceSunDirection.y / (referenceSunDirection * referenceSunDirection).sum().squareRoot()) * 180 / .pi

    /// The sun and sky colours together: what the Warm and Neutral buttons set.
    struct Colours: Equatable {
        var sun: SIMD3<Double>
        var skyHorizon: SIMD3<Double>
        var skyZenith: SIMD3<Double>

        /// The reference's late-afternoon light: orange sun, beige horizon.
        static let warm = Colours(sun: [1, 0.82, 0.62], skyHorizon: [0.78, 0.70, 0.62], skyZenith: [0.36, 0.46, 0.62])
        /// A barely warm sun, grey horizon, blue overhead.
        static let neutral = Colours(sun: [1, 0.97, 0.93], skyHorizon: [0.66, 0.68, 0.70], skyZenith: [0.36, 0.45, 0.60])
        /// A faintly blue sun under a blue sky: the default (step 17b).
        static let cool = Colours(sun: [0.94, 0.96, 1], skyHorizon: [0.58, 0.66, 0.78], skyZenith: [0.28, 0.40, 0.66])
    }

    var colours: Colours {
        get { Colours(sun: sunColour, skyHorizon: skyHorizon, skyZenith: skyZenith) }
        set { sunColour = newValue.sun; skyHorizon = newValue.skyHorizon; skyZenith = newValue.skyZenith }
    }

    /// Unit vector towards the sun.
    var sunDirection: SIMD3<Double> { FoldPlane(azimuth: sunAzimuth, elevation: sunElevation).normal }
}

// MARK: Loading

nonisolated extension Lighting {
    /// What a file that leaves a light setting out meant: the defaults before step 13a, the
    /// reference's warm light.
    static let forOlderFiles: Lighting = {
        var lighting = Lighting()
        lighting.colours = .warm
        return lighting
    }()

    /// A field missing from a saved file keeps its old value (`forOlderFiles`): step 4 files
    /// have no lighting at all and open with the reference's light.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Lighting.forOlderFiles
        sunAzimuth = try c.decodeIfPresent(Double.self, forKey: .sunAzimuth) ?? d.sunAzimuth
        sunElevation = try c.decodeIfPresent(Double.self, forKey: .sunElevation) ?? d.sunElevation
        sunSize = try c.decodeIfPresent(Double.self, forKey: .sunSize) ?? d.sunSize
        sunBrightness = try c.decodeIfPresent(Double.self, forKey: .sunBrightness) ?? d.sunBrightness
        sunColour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .sunColour) ?? d.sunColour
        skyBrightness = try c.decodeIfPresent(Double.self, forKey: .skyBrightness) ?? d.skyBrightness
        skyHorizon = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .skyHorizon) ?? d.skyHorizon
        skyZenith = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .skyZenith) ?? d.skyZenith
        bounces = try c.decodeIfPresent(Int.self, forKey: .bounces) ?? d.bounces
    }

    /// Every value inside what the renderer handles. Colours above 1 would be brightness in
    /// disguise; that's what the brightness values are for.
    func clamped() -> Lighting {
        var lighting = self
        // Wrapped like the camera's yaw: 270° is the same direction as −90°.
        lighting.sunAzimuth = remainder(sunAzimuth, 360)
        lighting.sunElevation = sunElevation.clamped(to: Self.sunElevationRange)
        lighting.sunSize = sunSize.clamped(to: Self.sunSizeRange)
        lighting.sunBrightness = sunBrightness.clamped(to: Self.sunBrightnessRange)
        lighting.sunColour = sunColour.clampedComponents(to: Self.colourRange)
        lighting.skyBrightness = skyBrightness.clamped(to: Self.skyBrightnessRange)
        lighting.skyHorizon = skyHorizon.clampedComponents(to: Self.colourRange)
        lighting.skyZenith = skyZenith.clampedComponents(to: Self.colourRange)
        lighting.bounces = bounces.clamped(to: Self.bounceRange)
        return lighting
    }
}
