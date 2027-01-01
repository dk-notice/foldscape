import simd

/// The GPU's float copy of the base shape; the enums become their SharedTypes.h values.
nonisolated extension BaseShapeUniforms {
    nonisolated init(_ shape: BaseShape) {
        let kind: BaseShapeKind = switch shape.kind {
        case .box: .box
        case .bevelledBox: .bevelledBox
        case .cylinder: .cylinder
        case .ring: .ring
        case .slab: .slab
        // A box rounded by its whole half-side is exactly a sphere: `roundedBoxDistance()`
        // shrinks the box to a point and measures `length(p) − size` (step 69d). So the sphere
        // has no shader case of its own, and adding it changed no kernel.
        case .sphere: .box
        }
        self.init(kind: kind, size: Float(shape.size), thickness: Float(shape.thickness),
                  rounding: Float(shape.kind == .sphere ? shape.size : shape.rounding))
    }
}
