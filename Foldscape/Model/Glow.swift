import Foundation

/// Glow (step 25b): an artistic layer, not light. Wherever the camera's ray passes close to the
/// shape it adds the glow's colour, so edges, rims and the mouths of crevices light up while faces
/// seen head-on barely change (`glowAlong` in `Marcher.h`). Part of the post settings (`Post.glow`):
/// saved, undone, blended. Strength and colour only change the present pass; turning it on and its
/// size change what the samples gather, so those restart the picture (`Post.forSamples`).
/// Off by default; older files have none.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct Glow: Codable, Equatable {
    var isShown = false
    /// How bright: the glow's colour × this × how much the ray passed close to the shape.
    var strength = 0.15
    /// How far from the shape it reaches, as a share of the shape's size (its bounding ball's
    /// radius), so one setting looks alike on a small and a large shape.
    var size = 0.02
    /// Linear light, like every scene colour.
    var colour: SIMD3<Double> = [1, 0.62, 0.32]

    static let strengthRange: ClosedRange<Double> = 0...10
    /// Past about 5 % the glow reaches the bounding ball's edge on some shapes and shows it as a circle.
    static let sizeRange: ClosedRange<Double> = 0.001...0.05
    static let colourRange: ClosedRange<Double> = 0...1

    /// The share of the shape's size the renderer sums the glow over; 0 when there is nothing to show.
    var sampledSize: Double { isShown && strength > 0 ? size : 0 }

    /// The most light the glow can add to a channel where the ray passed closest: its brightest
    /// colour channel × strength; 0 when hidden. Adaptive sampling weighs the glow's noise by it.
    var peakLight: Double { isShown ? (colour * strength).max() : 0 }
}

// MARK: Loading

nonisolated extension Glow {
    /// A field missing from a saved file keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Glow()
        isShown = try c.decodeIfPresent(Bool.self, forKey: .isShown) ?? d.isShown
        strength = try c.decodeIfPresent(Double.self, forKey: .strength) ?? d.strength
        size = try c.decodeIfPresent(Double.self, forKey: .size) ?? d.size
        colour = try c.decodeIfPresent(SIMD3<Double>.self, forKey: .colour) ?? d.colour
    }

    func clamped() -> Glow {
        var glow = self
        glow.strength = strength.clamped(to: Self.strengthRange)
        glow.size = size.clamped(to: Self.sizeRange)
        glow.colour = colour.clampedComponents(to: Self.colourRange)
        return glow
    }
}
