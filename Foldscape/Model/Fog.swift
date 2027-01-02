import Foundation

/// Distance fog (step 25a): what the camera sees fades into the sky the further away it is. The
/// fog takes the sky's colour in each direction, halo included, so an endless ground melts into the
/// sky at the horizon and looking towards the sun the haze glows; by `tintAmount` it takes a
/// colour of its own instead (step 87), which shows on a black backdrop.
///
/// Picture fog: only the camera's rays pass through it, and it doesn't dim the sunlight reaching
/// a surface. With `scatter` above 0 the lights also cast shafts through it (step 67a).
/// Part of the light (`Lighting.fog`): saved, undone and carried by the mixer with it. Off by
/// default; older files have none.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Fog: Codable, Equatable {
    var isShown = false
    /// How far away, in world units (camera distances with `scalesWithCamera`), a surface is half hidden (at the ground's height when the fog
    /// hugs the ground). Twice as far, three quarters hidden. The default 40 only veils the default
    /// scene (camera ~6 away), yet an endless ground still melts into the sky.
    var distance: Double = 40
    /// How quickly the fog thins with height above the ground (`Ground.height`, used even while the
    /// ground is hidden): 0 is even everywhere; at 1 it is half as thick 0.69 units up, at 4 already
    /// 0.17 units up.
    var hug: Double = 0
    /// How much of the fog is there, 0…1. Always 1 but during a mixer or timeline blend with fog on
    /// one end only, where it thins in (as `Ground.amount` dissolves a ground in). Saved, so Keep Mix
    /// keeps a half-thinned fog; Show fog sets it back to 1.
    var amount: Double = 1
    /// Volumetric single-scattering strength (0…1, step 67a): 0 keeps picture fog bit-identical;
    /// higher values scatter direct sun and extra lights through the fog to cast 3D light shafts.
    var scatter: Double = 0
    /// Henyey–Greenstein phase asymmetry (−0.8…0.95, step 67a): higher values concentrate bright
    /// forward-scattered god rays when looking toward a light; 0 gives even isotropic mist.
    var anisotropy: Double = 0.6
    /// How far the fog's colour is taken from the visible background's towards `tint`, 0…1
    /// (step 87). 0 is the fog as it always was, and changes no picture.
    var tintAmount: Double = 0
    /// The fog's own colour, by `tintAmount`, times `tintBrightness`: the light a wall of fog
    /// thick enough to hide everything shows. White at brightness 1 by default, a pale mist.
    var tint = SIMD3<Double>(1, 1, 1)
    var tintBrightness: Double = 1
    /// Where the fog begins in front of the camera, as a multiple of the camera's distance to
    /// its orbit target, as `Lens.focus` is (step 87): 0 is at the lens; at 1 whatever is
    /// nearer than the target stays clear. Measured along each ray.
    var start: Double = 0
    /// `distance` and `hug` count in camera distances instead of world units (step 88), so the
    /// haze and its light shafts look the same in the frame as the camera closes in: at
    /// distance 1 a surface at the orbit target is half hidden, at any zoom. Off, the fog
    /// belongs to the world, which a flight through a landscape wants.
    var scalesWithCamera = false

    /// Down to a hundredth of a unit, for haze in a close-up where the whole picture is a
    /// fraction of a unit deep (step 71-3).
    static let distanceRange: ClosedRange<Double> = 0.01...1000
    static let hugRange: ClosedRange<Double> = 0...10
    static let amountRange: ClosedRange<Double> = 0...1
    static let scatterRange: ClosedRange<Double> = 0...1
    static let anisotropyRange: ClosedRange<Double> = -0.8...0.95
    static let tintAmountRange: ClosedRange<Double> = 0...1
    static let tintBrightnessRange = Lighting.skyBrightnessRange
    static let startRange: ClosedRange<Double> = 0...10

    /// Whether the renderer draws it at all.
    var isVisible: Bool { isShown && amount > 0 }

    /// What `distance` and `hug` are multiples of, in world units: the camera's distance to its
    /// target while the fog scales with the camera, else 1.
    func unit(cameraDistance: Double) -> Double { scalesWithCamera ? cameraDistance : 1 }

    /// The fog's thickness at the ground, per world unit, for a camera `cameraDistance` from its
    /// target: light crossing a stretch `s` of even fog keeps exp(−density · s), so it is half
    /// gone at `distance` (× the camera's distance when the fog scales with it). 0 when not drawn.
    func density(cameraDistance: Double) -> Double {
        isVisible ? log(2) / (distance * unit(cameraDistance: cameraDistance)) * amount : 0
    }

    /// How quickly the fog thins with height, per world unit: `hug`, or `hug` per camera
    /// distance when the fog scales with the camera, so a low mist keeps its depth in the frame.
    func falloff(cameraDistance: Double) -> Double { hug / unit(cameraDistance: cameraDistance) }

    /// The same fog with `scalesWithCamera` set: `distance` and `hug` are rewritten in the new
    /// terms for a camera `cameraDistance` from its target, so the picture stays as it is.
    /// `keepsInRange` holds them to the tiles' ranges, which can change the picture at the
    /// ends (a world distance of 1000 seen from 0.001 away is a million camera distances); a
    /// blend passes false, as `Light.held` does.
    func scalingWithCamera(_ scales: Bool, cameraDistance: Double, keepsInRange: Bool = true) -> Fog {
        guard scales != scalesWithCamera else { return self }
        var fog = self
        // World units per old unit, over world units per new unit.
        let factor = scales ? 1 / cameraDistance : cameraDistance
        fog.distance = distance * factor
        fog.hug = hug / factor
        fog.scalesWithCamera = scales
        return keepsInRange ? fog.clamped() : fog
    }

    /// The fog's own colour as light: `tint` × `tintBrightness`.
    var tintLight: SIMD3<Double> { tint * tintBrightness }

    /// Where the fog begins, in world units along a ray, for a camera `distance` from its target.
    func startDistance(cameraDistance distance: Double) -> Double { start * distance }
}

// MARK: Loading

nonisolated extension Fog {
    /// A field missing from a saved file keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Fog()
        isShown = try c.decodeIfPresent(Bool.self, forKey: .isShown) ?? d.isShown
        distance = try c.decodeIfPresent(Double.self, forKey: .distance) ?? d.distance
        hug = try c.decodeIfPresent(Double.self, forKey: .hug) ?? d.hug
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? d.amount
        scatter = try c.decodeIfPresent(Double.self, forKey: .scatter) ?? d.scatter
        anisotropy = try c.decodeIfPresent(Double.self, forKey: .anisotropy) ?? d.anisotropy
        tintAmount = try c.decodeIfPresent(Double.self, forKey: .tintAmount) ?? d.tintAmount
        tint = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .tint) ?? d.tint
        tintBrightness = try c.decodeIfPresent(Double.self, forKey: .tintBrightness) ?? d.tintBrightness
        start = try c.decodeIfPresent(Double.self, forKey: .start) ?? d.start
        scalesWithCamera = try c.decodeIfPresent(Bool.self, forKey: .scalesWithCamera) ?? d.scalesWithCamera
    }

    func clamped() -> Fog {
        var fog = self
        fog.distance = distance.clamped(to: Self.distanceRange)
        fog.hug = hug.clamped(to: Self.hugRange)
        fog.amount = amount.clamped(to: Self.amountRange)
        fog.scatter = scatter.clamped(to: Self.scatterRange)
        fog.anisotropy = anisotropy.clamped(to: Self.anisotropyRange)
        fog.tintAmount = tintAmount.clamped(to: Self.tintAmountRange)
        fog.tint = tint.clampedComponents(to: Lighting.colourRange)
        fog.tintBrightness = tintBrightness.clamped(to: Self.tintBrightnessRange)
        fog.start = start.clamped(to: Self.startRange)
        return fog
    }
}
