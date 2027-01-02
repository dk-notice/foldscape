import Foundation
import simd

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
    /// With `sunFollowsCamera` the azimuth is measured from the camera's side instead of the
    /// world's +z: 0 is behind the camera (lit from the front), 90 from the right of the picture.
    var sunAzimuth = Lighting.referenceSunAzimuth
    var sunElevation = Lighting.referenceSunElevation
    /// The sun's apparent diameter. Bigger means softer shadow edges (the real sun is 0.53°;
    /// the reference's 4.6° is a hazy sun). 0 is a point: perfectly hard shadows.
    var sunSize = Lighting.referenceSunSize
    /// How strongly the sun lights a surface facing it. Doesn't change with the sun's size,
    /// so resizing only softens the shadows.
    var sunBrightness = 2.6
    var sunColour = Colours.cool.sun
    var skyBrightness = 0.55
    /// The sky's switch (step 71b-2b): off, the sky gives no light and, where it is the
    /// backdrop too, shows black, exactly as at brightness 0; its brightness and colours are
    /// kept for when it is switched on again. A separate backdrop is not the sky's and stays.
    var skyIsOn = true
    /// The sky fades from `skyHorizon` below to `skyZenith` above: half of each at the horizon,
    /// all `skyHorizon` from about 56° down, all `skyZenith` from about 56° up.
    var skyHorizon = Colours.cool.skyHorizon
    var skyZenith = Colours.cool.skyZenith
    /// The sky below the horizon (step 85): how far it is taken towards `skyBelow`, so that a
    /// floating shape's underside can fall into shadow. 0 leaves the sky as it was, the
    /// horizon colour all the way down; 1 is all `skyBelow` once the fade is through
    /// (`SkyBelowFade` in PathTracer.h). The sky above the horizon never changes with it.
    var skyBelowAmount = 0.0
    /// The colour the sky takes below the horizon, by `skyBelowAmount`; its brightness is the
    /// sky's. Black by default: no light from below.
    var skyBelow = SIMD3<Double>(0, 0, 0)
    /// The glow around the sun in the sky (and in the fog), as a multiple of the reference's
    /// (0.08 × the sun's light at its middle). 0 is off. Bounce rays never see it: they get the
    /// sun's light through next event estimation, and seeing it again would count it twice.
    var haloStrength: Double = 1
    /// How far from the sun's middle the halo is half as bright, in degrees. The default is the
    /// reference's halo, cos(angle)^24 (step 25a made it a setting).
    var haloSize = Lighting.referenceHaloSize
    /// How many surfaces a light path may touch: 1 is direct light only, 2 adds light
    /// reflected once off other surfaces (crevices brighten and pick up colour), and so on.
    var bounces = 3
    /// Whether the sun turns with the camera as it orbits side to side, so the picture stays lit
    /// from the same side (step 21a). Only the turn: elevation stays the world's, so tilting the
    /// view never drops the sun below the horizon or turns the sky upside down.
    var sunFollowsCamera = false
    /// The sun's switch (step 71b-1): off, the sun and its halo are out, and its brightness,
    /// angles and colour are kept for when it is switched on again.
    var sunIsOn = true
    /// Extra lights beside the sun, up to `maxExtraLights` (step 23a). Older files have none.
    var lights: [Light] = []
    /// Whether camera rays and fog see a separate backdrop instead of the illumination sky
    /// (step 65a). Bounce rays and reflections always see the sky above.
    var separateBackground = false
    /// Brightness of the separate backdrop (0 is pure black). Used only while `separateBackground` is on.
    var backgroundBrightness = 0.0
    /// Separate backdrop colours from horizon to zenith. Used only while `separateBackground` is on.
    var backgroundHorizon = SIMD3<Double>(0, 0, 0)
    var backgroundZenith = SIMD3<Double>(0, 0, 0)
    /// How far the separate backdrop is a pool of light instead of a fade from below to above
    /// (step 85): 0 is the fade, 1 a pool of `backgroundZenith` (its centre) behind the shape,
    /// falling off to `backgroundHorizon` (its edge). The inspector sets 0 or 1; a blend
    /// passes through what lies between, so one kind of backdrop turns into the other.
    var backgroundRadial = 0.0
    /// The pool's size: how far from its middle it is half way to the edge colour, as a share
    /// of the picture's height, so it keeps its size in the frame at any zoom or lens. The default was chosen on a
    /// sheet (owner, 2027-01-01).
    var backgroundRadialSize = 0.35
    /// Master multiplier for all self-emitting surfaces (per-colour emission, Emission driver, and Cut Face).
    var emissiveMultiplier = 1.0
    /// The switch of all glowing surfaces (step 71b-2b): off, none glows, as at multiplier 0,
    /// and the multiplier is kept.
    var emissiveIsOn = true
    /// Distance fog, coloured like the sky (step 25a). Off by default.
    var fog = Fog()

    /// A fixed maximum, so the shader loops over a fixed-size array (`MaxExtraLights` in
    /// SharedTypes.h must agree). The sun stays the main light, always there.
    static let maxExtraLights = 3
    static let sunElevationRange: ClosedRange<Double> = -90...90
    /// The sun's and a directional light's width in the sky, up to a quarter of it: past 45° a
    /// light is a scrim or a softbox overhead (step 71-3). A headlight's bulb keeps
    /// `Light.headlightSizeRange`.
    static let sunSizeRange: ClosedRange<Double> = 0...90
    static let sunBrightnessRange: ClosedRange<Double> = 0...20
    static let skyBrightnessRange: ClosedRange<Double> = 0...10
    /// A plain setting with a fixed maximum loop in the shader, not a function constant
    /// (AGENTS.md rule; measured in step 5). The 8 must match `MaxBounces` in SharedTypes.h.
    static let bounceRange: ClosedRange<Int> = 1...8
    static let colourRange: ClosedRange<Double> = 0...1
    static let skyBelowAmountRange: ClosedRange<Double> = 0...1
    static let backgroundRadialRange: ClosedRange<Double> = 0...1
    static let backgroundRadialSizeRange: ClosedRange<Double> = 0.05...4
    static let haloStrengthRange: ClosedRange<Double> = 0...20
    static let haloSizeRange: ClosedRange<Double> = 1...60
    static let emissiveMultiplierRange: ClosedRange<Double> = 0...20

    /// The reference's halo, cos(θ)^24, is half as bright at θ = acos(0.5^(1/24)) ≈ 13.7°.
    static let referenceHaloSize = acos(pow(0.5, 1.0 / 24)).degrees
    /// The power of cos θ that makes the halo half as bright at `haloSize`: cos(size)^power = ½.
    var haloPower: Double { log(0.5) / log(cos(haloSize.radians)) }

    private static let referenceSunDirection = SIMD3<Double>(0.75, 0.32, -0.55)
    static let referenceSunAzimuth = referenceSunDirection.azimuth
    /// The reference's sun disc, radius 0.04 at distance 1: about 4.6°.
    static let referenceSunSize = (2 * atan(0.04)).degrees
    static let referenceSunElevation = asin(referenceSunDirection.y / (referenceSunDirection * referenceSunDirection).sum().squareRoot()).degrees

    /// The sun and sky colours together: what the Warm, Neutral and Cool buttons set.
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

    /// The sun as a directional `Light`, so blending treats the sun and the extra lights alike.
    var sun: Light {
        get {
            Light(kind: .directional, azimuth: sunAzimuth, elevation: sunElevation, size: sunSize,
                  brightness: sunBrightness, colour: sunColour, followsCamera: sunFollowsCamera,
                  isOn: sunIsOn)
        }
        set {
            sunAzimuth = newValue.azimuth; sunElevation = newValue.elevation; sunSize = newValue.size
            sunBrightness = newValue.brightness; sunColour = newValue.colour
            sunFollowsCamera = newValue.followsCamera
            sunIsOn = newValue.isOn
        }
    }

    /// What the renderer gets: the sky's brightness, 0 while it is switched off.
    var effectiveSkyBrightness: Double { skyIsOn ? skyBrightness : 0 }
    /// What the renderer gets: the Emissive multiplier, 0 while glowing surfaces are switched off.
    var effectiveEmissiveMultiplier: Double { emissiveIsOn ? emissiveMultiplier : 0 }

    var colours: Colours {
        get { Colours(sun: sunColour, skyHorizon: skyHorizon, skyZenith: skyZenith) }
        set { sunColour = newValue.sun; skyHorizon = newValue.skyHorizon; skyZenith = newValue.skyZenith }
    }

    /// Unit vector towards the sun, in the world.
    func sunDirection(cameraYaw: Double) -> SIMD3<Double> { sun.direction(cameraYaw: cameraYaw) }
}

// MARK: Loading

nonisolated extension Lighting {
    /// A field missing from a saved file keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Lighting()
        sunAzimuth = try c.decodeIfPresent(Double.self, forKey: .sunAzimuth) ?? d.sunAzimuth
        sunElevation = try c.decodeIfPresent(Double.self, forKey: .sunElevation) ?? d.sunElevation
        sunSize = try c.decodeIfPresent(Double.self, forKey: .sunSize) ?? d.sunSize
        sunBrightness = try c.decodeIfPresent(Double.self, forKey: .sunBrightness) ?? d.sunBrightness
        sunColour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .sunColour) ?? d.sunColour
        skyBrightness = try c.decodeIfPresent(Double.self, forKey: .skyBrightness) ?? d.skyBrightness
        skyIsOn = try c.decodeIfPresent(Bool.self, forKey: .skyIsOn) ?? d.skyIsOn
        skyHorizon = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .skyHorizon) ?? d.skyHorizon
        skyZenith = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .skyZenith) ?? d.skyZenith
        skyBelowAmount = try c.decodeIfPresent(Double.self, forKey: .skyBelowAmount) ?? d.skyBelowAmount
        skyBelow = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .skyBelow) ?? d.skyBelow
        bounces = try c.decodeIfPresent(Int.self, forKey: .bounces) ?? d.bounces
        sunFollowsCamera = try c.decodeIfPresent(Bool.self, forKey: .sunFollowsCamera) ?? d.sunFollowsCamera
        sunIsOn = try c.decodeIfPresent(Bool.self, forKey: .sunIsOn) ?? d.sunIsOn
        lights = try c.decodeIfPresent([Light].self, forKey: .lights) ?? d.lights
        haloStrength = try c.decodeIfPresent(Double.self, forKey: .haloStrength) ?? d.haloStrength
        haloSize = try c.decodeIfPresent(Double.self, forKey: .haloSize) ?? d.haloSize
        separateBackground = try c.decodeIfPresent(Bool.self, forKey: .separateBackground) ?? d.separateBackground
        backgroundBrightness = try c.decodeIfPresent(Double.self, forKey: .backgroundBrightness) ?? d.backgroundBrightness
        backgroundHorizon = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .backgroundHorizon) ?? d.backgroundHorizon
        backgroundZenith = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .backgroundZenith) ?? d.backgroundZenith
        backgroundRadial = try c.decodeIfPresent(Double.self, forKey: .backgroundRadial) ?? d.backgroundRadial
        backgroundRadialSize = try c.decodeIfPresent(Double.self, forKey: .backgroundRadialSize) ?? d.backgroundRadialSize
        emissiveMultiplier = try c.decodeIfPresent(Double.self, forKey: .emissiveMultiplier) ?? d.emissiveMultiplier
        emissiveIsOn = try c.decodeIfPresent(Bool.self, forKey: .emissiveIsOn) ?? d.emissiveIsOn
        fog = try c.decodeIfPresent(Fog.self, forKey: .fog) ?? d.fog
    }

    /// Every value inside what the renderer handles. Colours above 1 would be brightness in
    /// disguise; that's what the brightness values are for.
    func clamped() -> Lighting {
        var lighting = self
        lighting.sun = sun.clamped()
        lighting.skyBrightness = skyBrightness.clamped(to: Self.skyBrightnessRange)
        lighting.skyHorizon = skyHorizon.clampedComponents(to: Self.colourRange)
        lighting.skyZenith = skyZenith.clampedComponents(to: Self.colourRange)
        lighting.skyBelowAmount = skyBelowAmount.clamped(to: Self.skyBelowAmountRange)
        lighting.skyBelow = skyBelow.clampedComponents(to: Self.colourRange)
        lighting.bounces = bounces.clamped(to: Self.bounceRange)
        lighting.lights = lights.prefix(Self.maxExtraLights).map { $0.clamped() }
        lighting.haloStrength = haloStrength.clamped(to: Self.haloStrengthRange)
        lighting.haloSize = haloSize.clamped(to: Self.haloSizeRange)
        lighting.backgroundBrightness = backgroundBrightness.clamped(to: Self.skyBrightnessRange)
        lighting.backgroundHorizon = backgroundHorizon.clampedComponents(to: Self.colourRange)
        lighting.backgroundZenith = backgroundZenith.clampedComponents(to: Self.colourRange)
        lighting.backgroundRadial = backgroundRadial.clamped(to: Self.backgroundRadialRange)
        lighting.backgroundRadialSize = backgroundRadialSize.clamped(to: Self.backgroundRadialSizeRange)
        lighting.emissiveMultiplier = emissiveMultiplier.clamped(to: Self.emissiveMultiplierRange)
        lighting.fog = fog.clamped()
        return lighting
    }
}
