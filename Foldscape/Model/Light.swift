import Foundation
import simd

/// One extra light beside the sun (step 23a): `Lighting.lights` holds up to
/// `Lighting.maxExtraLights` of them. Part of the scene: saved, undoable, blended.
///
/// Three kinds:
/// - **Directional**: like the sun, infinitely far, with a direction, an angular size (soft
///   shadows) and its own "follows camera". Angles use the sun's convention (`Lighting`).
/// - **Local**: a free-standing 3D sphere/point bulb placed spherically around `placement.position`
///   (`azimuth`, `elevation`, `localDistance`, turning with the camera when `followsCamera` is on)
///   with a world-unit bulb radius (`localRadius`, 0 = crisp point) and distance `falloff`. Its
///   `brightness` is defined at `localReferenceDistance` (fixed world units, independent of camera
///   zoom), so it can sit inside a fractal hollow or wrap closely around a specimen.
/// - **Headlight**: a light that travels with the camera, for crevices and insides the sun
///   can't reach: at the camera (where its shadows fall straight away from the viewer and
///   hardly show), or carried ahead of it along the view (`distanceAhead`, step 29b), where
///   they show and `size` softens them. `brightness` is what a surface facing it receives one
///   orbit distance of the camera's away from it; with `falloff` above 0 nearer is brighter and
///   farther darker, so zooming in keeps what you look at equally lit (owner chose,
///   2026-12-01). It can be narrowed to a beam along the camera's view (step 29).
///   Direction and the switch mean nothing for it and are kept as they are; the beam,
///   fall-off and distance mean nothing for a directional light.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Light: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case directional, local, headlight
    }

    var kind = Kind.directional
    /// Whether this light is aimed spherically via `azimuth`, `elevation`, and `followsCamera`
    /// (true for directional and local lights; false for a camera-attached headlight).
    var hasDirection: Bool { kind != .headlight }
    var azimuth = 0.0
    var elevation = 30.0
    var size = Lighting.referenceSunSize
    var brightness = 1.0
    var colour = SIMD3<Double>(1, 1, 1)
    /// As `Lighting.sunFollowsCamera`: the azimuth is then measured from the camera's turn.
    var followsCamera = false
    /// The light's switch (step 71b-1). Off, it lights nothing and keeps every setting, so it
    /// can be compared with and without, or kept in a scene for later. The renderer gets it at
    /// brightness 0 (`effectiveBrightness`), which the shader skips.
    var isOn = true
    /// Headlight only: the beam's whole cone angle in degrees, about the way the camera looks.
    /// `allRoundBeam` is a bare bulb shining every way (the only headlight before step 29).
    var beamWidth = Light.allRoundBeam
    /// Headlight only: how much of the beam, from its rim inwards, fades out. 0 is a hard-edged
    /// circle, 1 fades all the way from the middle (Blender's "spot blend").
    var beamEdge = 0.5
    /// Local light and headlight: how fast its light fades with distance. 1 is a real lamp
    /// (inverse square: twice as far, a quarter of the light), 0 lights near and far alike, as a
    /// big lamp far behind the camera would; between, the inverse square raised to this power.
    var falloff = 1.0
    /// Headlight only: how far ahead of the camera it is carried, along the view, as a share of
    /// the camera's orbit distance: 0 is at the camera, 1 the point the camera orbits. Off the
    /// camera its shadows show, and `size` (the bulb's width in degrees, seen from the camera)
    /// softens them. At 0 the bulb has no width, whatever `size` says (step 29b).
    var distanceAhead = 0.0
    /// Local light only: world-unit distance from `placement.position` along `direction(cameraYaw:)`.
    var localDistance = Light.defaultLocalDistance
    /// Local light only: sphere bulb radius in world units (0 is a crisp point light).
    var localRadius = Light.defaultLocalRadius

    static let brightnessRange = Lighting.sunBrightnessRange
    static let allRoundBeam = 360.0
    static let beamWidthRange: ClosedRange<Double> = 5...allRoundBeam
    static let beamEdgeRange: ClosedRange<Double> = 0...1
    static let falloffRange: ClosedRange<Double> = 0...1
    static let distanceAheadRange: ClosedRange<Double> = 0...2
    /// A headlight's Size is its bulb's width as the camera sees it, not a width in the sky: it
    /// keeps the 45° the sun had before step 71-3 widened the sun's.
    static let headlightSizeRange: ClosedRange<Double> = 0...45
    static let defaultLocalDistance = 3.5
    static let defaultLocalRadius = 0.25
    static let localDistanceRange: ClosedRange<Double> = 0...100
    static let localRadiusRange: ClosedRange<Double> = 0...10
    /// World distance at which a local light's `brightness` delivers 1× arriving radiance
    /// (independent of camera zoom, roughly the radius of a standard specimen).
    static let localReferenceDistance = 2.0

    /// What the light gives: its brightness, or nothing while it is switched off.
    var effectiveBrightness: Double { isOn ? brightness : 0 }

    /// The way to the light in the world, for a camera turned to `cameraYaw`. Directional & local.
    func direction(cameraYaw: Double) -> SIMD3<Double> {
        SIMD3(azimuth: worldAzimuth(cameraYaw: cameraYaw), elevation: elevation)
    }

    /// World position of a `.local` light spherically placed around `centre` (`placement.position`).
    func localPosition(cameraYaw: Double, around centre: SIMD3<Double>) -> SIMD3<Double> {
        centre + localDistance * direction(cameraYaw: cameraYaw)
    }

    /// Anchors a `.local` light at `worldPoint` (e.g. the camera's position) in spherical
    /// coordinates around `centre`, turning `followsCamera` off so orbiting away leaves it parked.
    mutating func place(at worldPoint: SIMD3<Double>, around centre: SIMD3<Double>) {
        let delta = worldPoint - centre
        let dist = simd_length(delta)
        followsCamera = false
        localDistance = dist.clamped(to: Self.localDistanceRange)
        guard dist > 1e-9 else { return }
        let unit = delta / dist
        elevation = unit.elevation.clamped(to: Lighting.sunElevationRange)
        if unit.x * unit.x + unit.z * unit.z > 1e-12 {
            azimuth = remainder(unit.azimuth, 360)
        }
    }

    func worldAzimuth(cameraYaw: Double) -> Double {
        followsCamera ? remainder(azimuth + cameraYaw, 360) : azimuth
    }

    /// The same light with the switch set, left where it is in the world for a camera turned to
    /// `cameraYaw`.
    func withFollowingCamera(_ follows: Bool, cameraYaw: Double) -> Light {
        var light = self
        light.azimuth = worldAzimuth(cameraYaw: cameraYaw)
        light.followsCamera = follows
        if follows { light.azimuth = remainder(light.azimuth - cameraYaw, 360) }
        return light
    }

    /// A fill light for `lighting`: from the side opposite the sun, a third as bright (1 with the
    /// sun off), white, as soft as the sun and following the camera if the sun does. Photographers' classic
    /// second light: it lifts the sun's shadows without making new ones of its own.
    static func fill(for lighting: Lighting) -> Light {
        Light(kind: .directional,
              azimuth: remainder(lighting.sunAzimuth + 180, 360),
              elevation: max(lighting.sunElevation, 15),
              size: lighting.sunSize,
              // With the sun off, a third of nothing would add an invisible light.
              brightness: lighting.sun.effectiveBrightness > 0 ? lighting.sunBrightness / 3 : 1,
              followsCamera: lighting.sunFollowsCamera)
    }

    /// The light **+** adds (step 71b-1): a local bulb where the fill light would shine from
    /// (opposite the sun, at least 15° up, as bright), as far from the shape's middle as the
    /// camera is (`reach`), lighting near and far alike. Chosen on `NewBulbSheets`: a bulb at
    /// a fixed distance with a real lamp's fall-off lit a small shape well and a big one
    /// (Megastructure, seen from 48 units) not at all, at any brightness the bar allows.
    static func bulb(for lighting: Lighting, reach: Double) -> Light {
        var light = fill(for: lighting)
        light.kind = .local
        light.localDistance = reach.clamped(to: localDistanceRange)
        light.falloff = 0
        return light
    }

    /// What a local light's tiles go back to (Option-click) and are compared with for their
    /// modified dot: fixed values, not the bulb **+** would add now, which moves with the
    /// camera and the sun. Fall-off 0 is the new bulb's.
    static let restingBulb: Light = {
        var light = Light(kind: .local)
        light.falloff = 0
        return light
    }()

    /// A new headlight is a gentle fill light: all round, lighting near and far alike, a
    /// quarter as bright as a surface in full light. Chosen on sheets of views from inside
    /// hollows of sunlit shapes (step 29): with a real lamp's fall-off the near walls burnt out
    /// white before the back of the hollow was lit, at any brightness.
    /// Its bulb is wide (30°), so that carried ahead of the camera its shadows are soft from
    /// the start; at the camera the width does nothing (step 29b).
    static let headlight = Light(kind: .headlight, size: 30, brightness: 0.25, falloff: 0)
}

// MARK: Loading

nonisolated extension Light {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Light()
        kind = (try? c.decodeIfPresent(Kind.self, forKey: .kind)) ?? d.kind
        azimuth = try c.decodeIfPresent(Double.self, forKey: .azimuth) ?? d.azimuth
        elevation = try c.decodeIfPresent(Double.self, forKey: .elevation) ?? d.elevation
        size = try c.decodeIfPresent(Double.self, forKey: .size) ?? d.size
        brightness = try c.decodeIfPresent(Double.self, forKey: .brightness) ?? d.brightness
        colour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .colour) ?? d.colour
        followsCamera = try c.decodeIfPresent(Bool.self, forKey: .followsCamera) ?? d.followsCamera
        // A file from before step 71b-1 has no switch: its lights are on.
        isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? d.isOn
        beamWidth = try c.decodeIfPresent(Double.self, forKey: .beamWidth) ?? d.beamWidth
        beamEdge = try c.decodeIfPresent(Double.self, forKey: .beamEdge) ?? d.beamEdge
        falloff = try c.decodeIfPresent(Double.self, forKey: .falloff) ?? d.falloff
        distanceAhead = try c.decodeIfPresent(Double.self, forKey: .distanceAhead) ?? d.distanceAhead
        localDistance = try c.decodeIfPresent(Double.self, forKey: .localDistance) ?? d.localDistance
        localRadius = try c.decodeIfPresent(Double.self, forKey: .localRadius) ?? d.localRadius
    }

    /// The sun's ranges (`Lighting`), so a light can do anything the sun can. The sun is clamped
    /// through this too.
    func clamped() -> Light {
        var light = self
        // Wrapped like the camera's yaw: 270° is the same direction as −90°; non-finite becomes 0.
        light.azimuth = azimuth.isFinite ? remainder(azimuth, 360) : 0
        light.elevation = elevation.clamped(to: Lighting.sunElevationRange)
        light.size = size.clamped(to: kind == .headlight ? Self.headlightSizeRange : Lighting.sunSizeRange)
        light.brightness = brightness.clamped(to: Self.brightnessRange)
        light.colour = colour.clampedComponents(to: Lighting.colourRange)
        light.beamWidth = beamWidth.clamped(to: Self.beamWidthRange)
        light.beamEdge = beamEdge.clamped(to: Self.beamEdgeRange)
        light.falloff = falloff.clamped(to: Self.falloffRange)
        light.distanceAhead = distanceAhead.clamped(to: Self.distanceAheadRange)
        light.localDistance = localDistance.clamped(to: Self.localDistanceRange)
        light.localRadius = localRadius.clamped(to: Self.localRadiusRange)
        return light
    }
}
