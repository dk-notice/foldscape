/// What the surface is made of: a matte (Lambertian) surface coloured from three sources,
/// layered in this order (`surfaceColour()` in Shaders/PathTracer.h):
/// 1. **Orbit trap:** `dark` to `light`, the reference's sandstone banding.
/// 2. **Fold history:** one colour per fold plane, picked by which planes mirrored the point
///    while the formula ran. `foldAmount` of it is laid over the banding, keeping the
///    banding's light and dark.
/// 3. **Slope:** `top` blended in on surfaces facing up (moss, dust, snow).
///
/// Colours are linear reflectance, 0…1: the share of light a surface reflects. The defaults
/// are written as screen colours and converted (`ScreenColour`), so they show as written; most
/// land between 0.2 and 0.6 reflectance, like real materials (step 13a). The banding started
/// as the reference's albedo() (reference/shadertoy/kifs_pt_bufferA.glsl), whose numbers,
/// used as linear, gave its pale look.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Material: Codable, Equatable {
    var dark = ScreenColour.linear([0.55, 0.36, 0.26])
    var light = ScreenColour.linear([0.82, 0.70, 0.54])
    var top = ScreenColour.linear([0.80, 0.77, 0.71])
    /// Colour `i` belongs to fold plane `i`. Always `planeColourCount` long, whatever the
    /// plane count, so adding and removing planes never loses a colour.
    var planeColours = Material.defaultPlaneColours
    /// 0: plain banding. 1: the plane colours replace the banding's hue entirely, keeping its
    /// light and dark. The default is 1: below it the banding's beige greys every plane colour.
    var foldAmount = 1.0
    /// Which folds choose the colour: 0 mostly the first (big patches), 1 mostly the
    /// last (fine detail), ½ all alike.
    var foldDetail = 0.1
    /// How much of `top` covers fully up-facing surfaces.
    var slopeAmount = 0.45
    /// The tilt from straight up, in degrees, where the top colour starts to appear.
    var slopeAngle = 60.0

    /// Above 1 a surface would reflect more light than reaches it.
    static let colourRange: ClosedRange<Double> = 0...1
    static let amountRange: ClosedRange<Double> = 0...1
    static let slopeAngleRange: ClosedRange<Double> = 1...90
    /// One per possible fold plane (`MaxPaletteColours` in SharedTypes.h; a test checks).
    static let planeColourCount = 7

    /// Earth tones that sit well with the sandstone: terracotta, ochre, moss, slate,
    /// cream, rust, olive (screen colours).
    static let defaultPlaneColours: [SIMD3<Double>] = [
        [0.70, 0.25, 0.14], [0.85, 0.60, 0.20], [0.35, 0.50, 0.25], [0.25, 0.38, 0.58],
        [0.90, 0.82, 0.62], [0.55, 0.18, 0.10], [0.55, 0.52, 0.30],
    ].map(ScreenColour.linear)
}

// MARK: Loading

nonisolated extension Material {
    /// What a file that leaves a material setting out meant: the defaults before step 13a (the
    /// reference's sandstone and step 7's plane colours, written straight into linear fields).
    static let forOlderFiles = Material(
        dark: [0.55, 0.36, 0.26], light: [0.86, 0.75, 0.61], top: [0.92, 0.89, 0.83],
        planeColours: [[0.70, 0.25, 0.14], [0.85, 0.60, 0.20], [0.35, 0.50, 0.25], [0.25, 0.38, 0.58],
                       [0.90, 0.82, 0.62], [0.55, 0.18, 0.10], [0.55, 0.52, 0.30]],
        foldAmount: 0.8)

    /// A field missing from a saved file keeps its old value (`forOlderFiles`), so older files
    /// open as they looked.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Material.forOlderFiles
        dark = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .dark) ?? d.dark
        light = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .light) ?? d.light
        top = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .top) ?? d.top
        planeColours = try c.decodeIfPresent([SIMD3<Double>].self, forKey: .planeColours) ?? d.planeColours
        foldAmount = try c.decodeIfPresent(Double.self, forKey: .foldAmount) ?? d.foldAmount
        foldDetail = try c.decodeIfPresent(Double.self, forKey: .foldDetail) ?? d.foldDetail
        slopeAmount = try c.decodeIfPresent(Double.self, forKey: .slopeAmount) ?? d.slopeAmount
        slopeAngle = try c.decodeIfPresent(Double.self, forKey: .slopeAngle) ?? d.slopeAngle
    }

    /// Every value inside what the renderer handles. A plane colour list of the wrong
    /// length is cut or topped up from the defaults.
    func clamped() -> Material {
        var material = self
        material.dark = dark.clampedComponents(to: Self.colourRange)
        material.light = light.clampedComponents(to: Self.colourRange)
        material.top = top.clampedComponents(to: Self.colourRange)
        var colours = Array(planeColours.prefix(Self.planeColourCount))
        while colours.count < Self.planeColourCount {
            colours.append(Self.defaultPlaneColours[colours.count])
        }
        material.planeColours = colours.map { $0.clampedComponents(to: Self.colourRange) }
        material.foldAmount = foldAmount.clamped(to: Self.amountRange)
        material.foldDetail = foldDetail.clamped(to: Self.amountRange)
        material.slopeAmount = slopeAmount.clamped(to: Self.amountRange)
        material.slopeAngle = slopeAngle.clamped(to: Self.slopeAngleRange)
        return material
    }
}
