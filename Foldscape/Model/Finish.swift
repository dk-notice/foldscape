import simd

/// How one part of the surface reflects: the two numbers of the Surface tab's Roughness and
/// Metal, for one color (step 33b). With `Material.finishPerColour` on, each plane color, each
/// gradient color and the top color has its own, so gold veins can run through matte stone.
/// The clear coat stays one for the whole surface: lacquer over an inlay is one layer.
nonisolated struct Finish: Codable, Equatable {
    /// 1 matte … 0 polished, as `Material.roughness`.
    var roughness = 1.0
    /// 0 stone … 1 metal, as `Material.metal`.
    var metal = 0.0

    static let matte = Finish()

    func clamped() -> Finish {
        Finish(roughness: roughness.clamped(to: Material.amountRange), metal: metal.clamped(to: Material.amountRange))
    }

    static func blend(_ a: Finish, _ b: Finish, _ t: Double) -> Finish {
        Finish(roughness: Blend.value(a.roughness, b.roughness, t), metal: Blend.value(a.metal, b.metal, t))
    }

    init(roughness: Double = 1.0, metal: Double = 0.0) {
        self.roughness = roughness
        self.metal = metal
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        roughness = try c.decodeIfPresent(Double.self, forKey: .roughness) ?? 1.0
        metal = try c.decodeIfPresent(Double.self, forKey: .metal) ?? 0.0
    }
}
