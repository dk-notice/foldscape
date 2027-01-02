import Foundation
import simd

/// Named studio and outdoor lighting moods (step 52c): the Light tab's quick mood chips.
/// Like `MaterialPreset`, applying a mood writes plain numbers into `Lighting` (nothing extra is
/// stored in scene files), so every setting stays editable and blends cleanly in the Mixer and
/// Timeline. Each mood sets `followsCamera = true` so key and rim directions read consistently
/// from any camera orbit angle, while leaving `fog` and `bounces` untouched. The two macro
/// moods (step 90) hold their main light on an arm fixed to the camera instead
/// (`Light.travelsWithCamera`), so it keeps its place, size and fall-off in a close-up too.
nonisolated struct LightingMood: Equatable {
    var name: String
    var help: String
    var sun: Light
    var extraLights: [Light]
    var skyBrightness: Double
    var skyHorizon: SIMD3<Double>
    var skyZenith: SIMD3<Double>
    var haloStrength: Double
    var haloSize: Double
    /// The mood is made for light passing through the shape (Surface → Light Through):
    /// applied to a shape with no Subsurface, the window says where to switch it on.
    var wantsSubsurface = false

    /// Museum specimen on pure black: warm-neutral front-right key and cool back-left rim.
    static let pureBlack = LightingMood(
        name: "Pure Black",
        help: "Pure black studio backdrop with a soft front key and cool rim light (follows camera).",
        sun: Light(kind: .directional, azimuth: 42, elevation: 34, size: 10, brightness: 2.8,
                   colour: [1.0, 0.96, 0.90], followsCamera: true),
        extraLights: [
            Light(kind: .directional, azimuth: -135, elevation: 22, size: 16, brightness: 0.85,
                  colour: [0.76, 0.86, 1.0], followsCamera: true),
        ],
        skyBrightness: 0,
        skyHorizon: [0, 0, 0],
        skyZenith: [0, 0, 0],
        haloStrength: 0,
        haloSize: Lighting.referenceHaloSize
    )

    /// Soft dark charcoal cyclorama studio with cool key and opposing rim/fill.
    static let charcoal = LightingMood(
        name: "Charcoal",
        help: "Dark charcoal studio backdrop with a balanced key and cool opposing rim light (follows camera).",
        sun: Light(kind: .directional, azimuth: 48, elevation: 32, size: 12, brightness: 2.2,
                   colour: [0.95, 0.96, 1.0], followsCamera: true),
        extraLights: [
            Light(kind: .directional, azimuth: -125, elevation: 24, size: 16, brightness: 1.1,
                  colour: [0.72, 0.84, 1.0], followsCamera: true),
        ],
        skyBrightness: 0.03,
        skyHorizon: [0.06, 0.065, 0.08],
        skyZenith: [0.015, 0.018, 0.025],
        haloStrength: 0,
        haloSize: Lighting.referenceHaloSize
    )

    /// High-contrast macro rim lighting: strong warm key behind the shape, gentle cool front fill.
    static let rimLit = LightingMood(
        name: "Rim Lit",
        help: "Strong back-edge light with a gentle front fill over a dark backdrop for dramatic silhouettes (follows camera).",
        sun: Light(kind: .directional, azimuth: 148, elevation: 24, size: 10, brightness: 3.2,
                   colour: [1.0, 0.94, 0.82], followsCamera: true),
        extraLights: [
            Light(kind: .directional, azimuth: -55, elevation: 16, size: 18, brightness: 0.75,
                  colour: [0.76, 0.84, 1.0], followsCamera: true),
        ],
        skyBrightness: 0.02,
        skyHorizon: [0.03, 0.035, 0.045],
        skyZenith: [0.008, 0.01, 0.015],
        haloStrength: 0,
        haloSize: Lighting.referenceHaloSize
    )

    /// Low warm afternoon sun with a glowing atmospheric sky halo and crisp outdoor shadows.
    static let goldenHour = LightingMood(
        name: "Golden Hour",
        help: "Low warm afternoon sun with a glowing atmospheric sky halo (follows camera).",
        sun: Light(kind: .directional, azimuth: 62, elevation: 14, size: 6, brightness: 3.2,
                   colour: Lighting.Colours.warm.sun, followsCamera: true),
        extraLights: [],
        skyBrightness: 0.35,
        skyHorizon: Lighting.Colours.warm.skyHorizon,
        skyZenith: Lighting.Colours.warm.skyZenith,
        haloStrength: 1.5,
        haloSize: 18
    )

    /// A close-up on black (step 90): a big, near bulb off to the upper right, travelling with
    /// the camera, and the sun as a faint cool rim from behind. Its fall-off is half a real
    /// lamp's: with the whole of it, the far half of a wall-to-wall close-up went dark.
    /// Chosen by the owner on `MoodSheets` (candidate E, 2027-01-01).
    static let macroSoftbox = LightingMood(
        name: "Macro Softbox",
        help: "A big, close, soft light from the upper right on black, with a faint cool rim (travels with the camera).",
        sun: Light(kind: .directional, azimuth: -140, elevation: 25, size: 16, brightness: 0.5,
                   colour: [0.74, 0.85, 1.0], followsCamera: true),
        extraLights: [
            Light(kind: .local, azimuth: 55, elevation: 35, brightness: 3, colour: [1.0, 0.97, 0.93],
                  followsCamera: true, falloff: 0.5, localDistance: 1, localRadius: 0.35,
                  travelsWithCamera: true, referenceDistance: 1),
        ],
        skyBrightness: 0,
        skyHorizon: [0, 0, 0],
        skyZenith: [0, 0, 0],
        haloStrength: 0,
        haloSize: Lighting.referenceHaloSize
    )

    /// Thin parts lit from behind (step 90): a molten orange bulb behind the shape and to the
    /// left, travelling with the camera, and the sun as a low warm key grazing in from the
    /// right. The glow through fins and petals needs Subsurface; without it the backlight
    /// draws a rim along the edges the key leaves dark. Chosen by the owner on `MoodSheets`
    /// (candidate C, 2027-01-01).
    static let backlitCoral = LightingMood(
        name: "Backlit Coral",
        help: "A molten backlight behind the shape and a low warm key from the right, on black. Thin parts glow with Surface → Light Through → Subsurface on (travels with the camera).",
        sun: Light(kind: .directional, azimuth: 100, elevation: 14, size: 8, brightness: 1.2,
                   colour: [1.0, 0.84, 0.66], followsCamera: true),
        extraLights: [
            Light(kind: .local, azimuth: -130, elevation: 20, brightness: 8, colour: [1.0, 0.42, 0.12],
                  followsCamera: true, falloff: 1, localDistance: 1, localRadius: 0.3,
                  travelsWithCamera: true, referenceDistance: 1),
        ],
        skyBrightness: 0,
        skyHorizon: [0, 0, 0],
        skyZenith: [0, 0, 0],
        haloStrength: 0,
        haloSize: Lighting.referenceHaloSize,
        wantsSubsurface: true
    )

    /// In the order of the chips, two to a row.
    static let all: [LightingMood] = [.pureBlack, .charcoal, .rimLit, .goldenHour, .macroSoftbox, .backlitCoral]
}

nonisolated extension Lighting {
    /// Returns a copy of this lighting with `mood`'s lights, sky and halo applied, preserving
    /// `fog` and `bounces`. A separate backdrop goes back to being the sky, the mood's whole
    /// look, unless `keepingBackdrop` (step 71-2: a series of pictures lit differently against
    /// one background); its brightness and colours stay stored either way.
    func applying(_ mood: LightingMood, keepingBackdrop: Bool = false) -> Lighting {
        var lighting = self
        lighting.sun = mood.sun
        // The headlight is the camera's own lamp, with a switch of its own (step 71b-1): a
        // mood sets the lights around the shape and leaves it as it is, on or off.
        lighting.lights = mood.extraLights + lights.filter { $0.kind == .headlight }
        // A mood sets the sky, so it switches it on, as it does the sun (step 71b-2b).
        lighting.skyIsOn = true
        lighting.skyBrightness = mood.skyBrightness
        lighting.skyHorizon = mood.skyHorizon
        lighting.skyZenith = mood.skyZenith
        // None of these moods darkens the sky below the horizon; the colour stays stored.
        lighting.skyBelowAmount = 0
        if !keepingBackdrop { lighting.separateBackground = false }
        lighting.haloStrength = mood.haloStrength
        lighting.haloSize = mood.haloSize
        return lighting.clamped()
    }

    /// A separate backdrop that starts as the sky looks now (step 71-2, Match Sky): the sky's
    /// brightness and colours copied into the backdrop's, to darken or tint from there while
    /// the sky goes on lighting the shape.
    func withBackdropMatchingSky() -> Lighting {
        var lighting = self
        lighting.separateBackground = true
        lighting.backgroundBrightness = skyBrightness
        lighting.backgroundHorizon = skyHorizon
        lighting.backgroundZenith = skyZenith
        // The sky is a fade from below to above, never a pool.
        lighting.backgroundRadial = 0
        return lighting
    }

    /// Whether this lighting matches `mood` closely enough to highlight its quick chip. A mood
    /// is the lights and the sky: a separate backdrop, kept or switched on afterwards, doesn't
    /// unmatch it (step 71-2), and neither does a headlight, which a mood leaves alone (step
    /// 71b-1). A mood's lights are on: one switched off unmatches it.
    func matches(_ mood: LightingMood) -> Bool {
        func lightMatches(_ a: Light, _ b: Light) -> Bool {
            a.kind == b.kind
                && a.isOn == b.isOn
                && a.followsCamera == b.followsCamera
                && abs(remainder(a.azimuth - b.azimuth, 360)) < 1e-3
                && abs(a.elevation - b.elevation) < 1e-3
                && abs(a.size - b.size) < 1e-3
                && abs(a.brightness - b.brightness) < 1e-3
                && simd_distance(a.colour, b.colour) < 1e-3
                && (a.kind != .local || localPartsMatch(a, b))
        }
        // What only a local light reads (step 90, the first moods with one): where the bulb
        // stands, its size, its fall-off and its beam.
        func localPartsMatch(_ a: Light, _ b: Light) -> Bool {
            a.travelsWithCamera == b.travelsWithCamera
                && abs(a.localDistance - b.localDistance) < 1e-3
                && abs(a.localRadius - b.localRadius) < 1e-3
                && abs(a.referenceDistance - b.referenceDistance) < 1e-3
                && abs(a.falloff - b.falloff) < 1e-3
                && abs(a.beamWidth - b.beamWidth) < 1e-3
                && abs(a.beamEdge - b.beamEdge) < 1e-3
                && simd_distance(a.aimOffset, b.aimOffset) < 1e-3
        }
        let placed = lights.filter { $0.kind != .headlight }
        guard lightMatches(sun, mood.sun),
              placed.count == mood.extraLights.count,
              zip(placed, mood.extraLights).allSatisfy(lightMatches),
              skyIsOn,
              abs(skyBrightness - mood.skyBrightness) < 1e-3,
              simd_distance(skyHorizon, mood.skyHorizon) < 1e-3,
              simd_distance(skyZenith, mood.skyZenith) < 1e-3,
              skyBelowAmount < 1e-3,
              abs(haloStrength - mood.haloStrength) < 1e-3,
              mood.haloStrength == 0 || abs(haloSize - mood.haloSize) < 1e-3 else {
            return false
        }
        return true
    }
}
