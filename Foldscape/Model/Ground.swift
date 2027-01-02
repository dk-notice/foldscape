/// A level ground under the fractal (step 24): the plane y = `height`, seen from above only,
/// matte or with a shine (step 30b), flat or rippled (step 30c). Endless, or a disc of `radius`
/// centred under the fractal's placement, so it moves with the shape. Off by default; older files
/// have none.
///
/// The renderer meets it exactly per ray (Shaders/Ground.h), not by marching, so an endless
/// ground costs no more than a disc.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Ground: Codable, Equatable {
    enum Shape: String, Codable, CaseIterable {
        case endless, disc
    }
    /// The pattern of the ripples (Shaders/Ground.h): wave trains running one way, as wind
    /// raises; circles spreading from under the fractal; or an irregular surface with no direction.
    enum RipplePattern: String, Codable, CaseIterable {
        case waves, rings, choppy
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
    /// A disc's soft edge (step 86): the share of its radius, counted in from the rim, over which
    /// it dissolves into what is behind it. 0 is the hard edge; 1 fades from the middle. Unused
    /// when endless.
    var edgeFade = 0.0
    /// How much of the ground is there, 0…1. Always 1 but during a mixer or timeline blend with a
    /// ground on one end only, where it dissolves in: each ray passes through with probability
    /// 1 − amount. Saved, so Keep Mix keeps a half-dissolved ground; Show Ground sets it back to 1.
    var amount: Double = 1
    /// Ripples (step 30c): how steep the waves are, as their slope (root mean square). 0 is the
    /// flat ground. They tilt what the ground reflects and how light falls on it; the plane
    /// itself stays flat.
    var ripples = 0.0
    /// The longest wave's length in world units.
    var rippleSize = 0.3
    var ripplePattern = RipplePattern.choppy
    /// Wind direction in degrees (−180…180; 0 runs along +x) for Waves and Choppy ripples.
    var rippleAngle = 0.0
    /// Water drift in wave cycles (keyframeable on the Timeline for animated ripples).
    var ripplePhase = 0.0

    static let heightRange: ClosedRange<Double> = -20...20
    static let colourRange: ClosedRange<Double> = 0...1
    static let shineRange: ClosedRange<Double> = 0...1
    static let radiusRange: ClosedRange<Double> = 0.1...50
    static let edgeFadeRange: ClosedRange<Double> = 0...1
    static let amountRange: ClosedRange<Double> = 0...1
    static let ripplesRange: ClosedRange<Double> = 0...1
    static let rippleSizeRange: ClosedRange<Double> = 0.01...10
    static let rippleAngleRange: ClosedRange<Double> = -180...180
    static let ripplePhaseRange: ClosedRange<Double> = -1000...1000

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
        // A choice a later version added takes the default rather than refusing the file.
        shape = (try? c.decodeIfPresent(Shape.self, forKey: .shape)) ?? d.shape
        radius = try c.decodeIfPresent(Double.self, forKey: .radius) ?? d.radius
        edgeFade = try c.decodeIfPresent(Double.self, forKey: .edgeFade) ?? d.edgeFade
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? d.amount
        ripples = try c.decodeIfPresent(Double.self, forKey: .ripples) ?? d.ripples
        rippleSize = try c.decodeIfPresent(Double.self, forKey: .rippleSize) ?? d.rippleSize
        ripplePattern = (try? c.decodeIfPresent(RipplePattern.self, forKey: .ripplePattern)) ?? d.ripplePattern
        rippleAngle = try c.decodeIfPresent(Double.self, forKey: .rippleAngle) ?? d.rippleAngle
        ripplePhase = try c.decodeIfPresent(Double.self, forKey: .ripplePhase) ?? d.ripplePhase
    }

    func clamped() -> Ground {
        var ground = self
        ground.height = height.clamped(to: Self.heightRange)
        ground.colour = colour.clampedComponents(to: Self.colourRange)
        ground.roughness = roughness.clamped(to: Self.shineRange)
        ground.metal = metal.clamped(to: Self.shineRange)
        ground.radius = radius.clamped(to: Self.radiusRange)
        ground.edgeFade = edgeFade.clamped(to: Self.edgeFadeRange)
        ground.amount = amount.clamped(to: Self.amountRange)
        ground.ripples = ripples.clamped(to: Self.ripplesRange)
        ground.rippleSize = rippleSize.clamped(to: Self.rippleSizeRange)
        ground.rippleAngle = rippleAngle.clamped(to: Self.rippleAngleRange)
        ground.ripplePhase = ripplePhase.clamped(to: Self.ripplePhaseRange)
        return ground
    }
}
