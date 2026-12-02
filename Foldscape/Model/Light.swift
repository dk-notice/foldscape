import Foundation
import simd

/// One extra light beside the sun (step 23a): `Lighting.lights` holds up to
/// `Lighting.maxExtraLights` of them. Part of the scene: saved, undoable, blended.
///
/// Two kinds:
/// - **Directional**: like the sun, infinitely far, with a direction, an angular size (soft
///   shadows) and its own "follows camera". Angles use the sun's convention (`Lighting`).
/// - **Headlight**: a point light at the camera, for crevices and insides the sun can't reach.
///   Its shadows fall straight away from the viewer, so they hardly show. `brightness` is what a
///   surface facing it receives at the camera's orbit distance; nearer is brighter, farther darker
///   (inverse square), so zooming in keeps what you look at equally lit (owner chose, 2026-12-01).
///   Direction, size and the switch mean nothing for it and are kept as they are.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Light: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case directional, headlight
    }

    var kind = Kind.directional
    var azimuth = 0.0
    var elevation = 30.0
    var size = Lighting.referenceSunSize
    var brightness = 1.0
    var colour = SIMD3<Double>(1, 1, 1)
    /// As `Lighting.sunFollowsCamera`: the azimuth is then measured from the camera's turn.
    var followsCamera = false

    static let brightnessRange = Lighting.sunBrightnessRange

    /// The way to the light in the world, for a camera turned to `cameraYaw`. Directional only.
    func direction(cameraYaw: Double) -> SIMD3<Double> {
        SIMD3(azimuth: worldAzimuth(cameraYaw: cameraYaw), elevation: elevation)
    }

    func worldAzimuth(cameraYaw: Double) -> Double {
        followsCamera ? remainder(azimuth + cameraYaw, 360) : azimuth
    }

    /// The same light with the switch set, left where it is in the world for a camera turned to
    /// `cameraYaw` (as `Lighting.withSunFollowingCamera`).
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
              brightness: lighting.sunBrightness > 0 ? lighting.sunBrightness / 3 : 1,
              followsCamera: lighting.sunFollowsCamera)
    }

    /// A headlight that opens up crevices without washing out the colours under the default
    /// sun (1.5 turned the default shape nearly white on screen; 0.5 chosen by eye, step 23a).
    static let headlight = Light(kind: .headlight, brightness: 0.5)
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
    }

    /// The sun's ranges (`Lighting`), so a light can do anything the sun can. The sun is clamped
    /// through this too.
    func clamped() -> Light {
        var light = self
        // Wrapped like the camera's yaw: 270° is the same direction as −90°.
        light.azimuth = remainder(azimuth, 360)
        light.elevation = elevation.clamped(to: Lighting.sunElevationRange)
        light.size = size.clamped(to: Lighting.sunSizeRange)
        light.brightness = brightness.clamped(to: Self.brightnessRange)
        light.colour = colour.clampedComponents(to: Lighting.colourRange)
        return light
    }
}
