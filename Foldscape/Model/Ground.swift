/// A level ground under the fractal (step 24): the plane y = `height`, seen from above only,
/// matte or with a shine (step 30b). Endless, or a disc of `radius` centred under the fractal's placement, so it moves with
/// the shape. Off by default; older files have none.
///
/// The renderer meets it exactly per ray (Shaders/Ground.h), not by marching, so an endless
/// ground costs no more than a disc.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Ground: Codable, Equatable {
    enum Shape: String, Codable, CaseIterable {
        case endless, disc
    }

    var isShown = false
    /// World y of the plane. Show Ground and Touch Shape set it to the shape's lowest point.
    var height: Double = -1
    /// Reflectance in linear light, 0…1 per channel: above 1 it would give back more light than it
    /// receives. The default is the mid grey the owner picked from step 24a's sheet.
    var colour = SIMD3<Double>(repeating: 0.25)
    /// How the ground reflects, as the fractal's `Material.roughness` and `metal` do (step 30b):
    /// 1 and 0 are matte, and the shader then keeps its matte ground code. A mirror is metal 1 at
    /// roughness 0 in white; still water or polished stone a dark colour at metal 0, roughness 0.
    var roughness = 1.0
    var metal = 0.0
    var shape = Shape.endless
    /// A disc's radius in world units; unused when endless.
    var radius: Double = 3
    /// How much of the ground is there, 0…1. Always 1 but during a mixer or timeline blend with a
    /// ground on one end only, where it dissolves in: each ray passes through with probability
    /// 1 − amount. Saved, so Keep Mix keeps a half-dissolved ground; Show Ground sets it back to 1.
    var amount: Double = 1

    static let heightRange: ClosedRange<Double> = -20...20
    static let colourRange: ClosedRange<Double> = 0...1
    static let shineRange: ClosedRange<Double> = 0...1
    static let radiusRange: ClosedRange<Double> = 0.1...50
    static let amountRange: ClosedRange<Double> = 0...1

    /// Whether the renderer draws it at all.
    var isVisible: Bool { isShown && amount > 0 }
}

// MARK: Loading

nonisolated extension Ground {
    /// A field missing from a saved file keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Ground()
        isShown = try c.decodeIfPresent(Bool.self, forKey: .isShown) ?? d.isShown
        height = try c.decodeIfPresent(Double.self, forKey: .height) ?? d.height
        colour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .colour) ?? d.colour
        roughness = try c.decodeIfPresent(Double.self, forKey: .roughness) ?? d.roughness
        metal = try c.decodeIfPresent(Double.self, forKey: .metal) ?? d.metal
        shape = try c.decodeIfPresent(Shape.self, forKey: .shape) ?? d.shape
        radius = try c.decodeIfPresent(Double.self, forKey: .radius) ?? d.radius
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? d.amount
    }

    func clamped() -> Ground {
        var ground = self
        ground.height = height.clamped(to: Self.heightRange)
        ground.colour = colour.clampedComponents(to: Self.colourRange)
        ground.roughness = roughness.clamped(to: Self.shineRange)
        ground.metal = metal.clamped(to: Self.shineRange)
        ground.radius = radius.clamped(to: Self.radiusRange)
        ground.amount = amount.clamped(to: Self.amountRange)
        return ground
    }
}
