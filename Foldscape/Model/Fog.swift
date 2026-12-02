import Foundation

/// Distance fog (step 25a): what the camera sees fades into the sky the further away it is. The
/// fog takes the sky's colour in each direction, halo included, so an endless ground melts into the
/// sky at the horizon and looking towards the sun the haze glows.
///
/// Picture fog: only the camera's rays pass through it. It casts no light shafts and doesn't dim the
/// sunlight reaching a surface (true fog needs volume path tracing; parked in docs/ideas.md).
/// Part of the light (`Lighting.fog`): saved, undone and carried by the mixer with it. Off by
/// default; older files have none.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Fog: Codable, Equatable {
    var isShown = false
    /// How far away, in world units, a surface is half hidden (at the ground's height when the fog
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

    static let distanceRange: ClosedRange<Double> = 0.1...1000
    static let hugRange: ClosedRange<Double> = 0...10
    static let amountRange: ClosedRange<Double> = 0...1

    /// Whether the renderer draws it at all.
    var isVisible: Bool { isShown && amount > 0 }

    /// The fog's thickness at the ground, per world unit: light crossing a stretch `s` of even fog
    /// keeps exp(−density · s), so it is half gone at `distance`. 0 when not drawn.
    var density: Double { isVisible ? log(2) / distance * amount : 0 }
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
    }

    func clamped() -> Fog {
        var fog = self
        fog.distance = distance.clamped(to: Self.distanceRange)
        fog.hug = hug.clamped(to: Self.hugRange)
        fog.amount = amount.clamped(to: Self.amountRange)
        return fog
    }
}
