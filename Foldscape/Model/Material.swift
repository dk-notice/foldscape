/// What the surface is made of: a matte (Lambertian) sandstone whose colour runs from
/// `dark` to `light` with the orbit trap, whitening towards `top` on upward-facing surfaces.
/// The reference's albedo() in reference/shadertoy/kifs_pt_bufferA.glsl.
///
/// No inspector controls yet: step 7 (materials) redesigns this. It is in the model now so
/// the renderer reads it like everything else, and the furnace test can make the surface white.
/// Colours are linear reflectance, 0…1: the share of light a surface reflects.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Material: Codable, Equatable {
    var dark = SIMD3<Double>(0.55, 0.36, 0.26)
    var light = SIMD3<Double>(0.86, 0.75, 0.61)
    var top = SIMD3<Double>(0.92, 0.89, 0.83)

    /// Above 1 a surface would reflect more light than reaches it.
    static let colourRange: ClosedRange<Double> = 0...1
}

// MARK: Loading

nonisolated extension Material {
    /// A field missing from a saved file keeps its default, so older files still open.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Material()
        dark = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .dark) ?? d.dark
        light = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .light) ?? d.light
        top = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .top) ?? d.top
    }

    func clamped() -> Material {
        Material(dark: dark.clampedComponents(to: Self.colourRange),
                 light: light.clampedComponents(to: Self.colourRange),
                 top: top.clampedComponents(to: Self.colourRange))
    }
}
