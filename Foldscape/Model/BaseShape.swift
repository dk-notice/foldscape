/// The solid the fold stack is carved from: after the last iteration the point is measured
/// against this shape (`baseShapeDistance()` in DistanceEstimate.h, docs/math.md "Base shapes").
/// The box is the KIFS's; the slab, cylinder and ring are the folded megastructure's pieces.
/// The sphere (step 69d) is a box rounded all the way, under a name of its own: the renderer
/// draws it as one (`BaseShapeUniforms.init`), so it needed no shader code.
///
/// Self-contained on purpose: step 12 morphs between two shapes by blending two of these.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct BaseShape: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case box, bevelledBox, cylinder, ring, slab, sphere

        var name: String {
            switch self {
            case .box: "Box"
            case .bevelledBox: "Beveled box"
            case .cylinder: "Cylinder"
            case .ring: "Ring"
            case .slab: "Slab"
            case .sphere: "Sphere"
            }
        }

        /// The cylinder's height, the ring's tube and the slab's thickness; the boxes have none.
        var usesThickness: Bool { self == .cylinder || self == .ring || self == .slab }
        /// A ring and a sphere are already round all over.
        var usesRounding: Bool { self != .ring && self != .sphere }
    }

    var kind = Kind.box
    /// Box and bevelled box: half the side. Cylinder and sphere: radius. Ring: radius to the
    /// tube's centre. Slab: half the width and depth.
    var size: Double = 1
    /// Cylinder: half the height. Ring: the tube's radius. Slab: half the thickness. All along y.
    var thickness: Double = 0.25
    /// How far the edges are rounded off; for the bevelled box, how far they're cut off flat.
    /// Never grows the shape (the shader takes it from the inside) and is capped there at the
    /// shape's smallest half-size.
    var rounding: Double = 0

    /// The rounding past which more changes nothing: the shader caps it at the shape's smallest
    /// half-size (`baseShapeDistance()`'s `min`s). The inspector's tile scrubs up to here; a
    /// larger stored value is kept as it is (`BaseShapeTests`).
    var roundingLimit: Double {
        switch kind {
        case .box, .bevelledBox: size
        case .cylinder, .slab: min(size, thickness)
        case .ring, .sphere: 0
        }
    }

    static let sizeRange: ClosedRange<Double> = 0.1...2
    static let thicknessRange: ClosedRange<Double> = 0.01...2
    static let roundingRange: ClosedRange<Double> = 0...1
}

// MARK: Loading

nonisolated extension BaseShape {
    /// A field missing from a saved file keeps its default; a shape name this version doesn't
    /// know becomes a box.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = BaseShape()
        kind = (try? c.decodeIfPresent(Kind.self, forKey: .kind)) ?? d.kind
        size = try c.decodeIfPresent(Double.self, forKey: .size) ?? d.size
        thickness = try c.decodeIfPresent(Double.self, forKey: .thickness) ?? d.thickness
        rounding = try c.decodeIfPresent(Double.self, forKey: .rounding) ?? d.rounding
    }

    func clamped() -> BaseShape {
        var shape = self
        shape.size = size.clamped(to: Self.sizeRange)
        shape.thickness = thickness.clamped(to: Self.thicknessRange)
        shape.rounding = rounding.clamped(to: Self.roundingRange)
        return shape
    }
}
