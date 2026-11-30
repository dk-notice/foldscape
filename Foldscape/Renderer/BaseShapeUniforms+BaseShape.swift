import simd

/// The GPU's float copy of the base shape; the enums become their SharedTypes.h values.
extension BaseShapeUniforms {
    nonisolated init(_ shape: BaseShape) {
        let kind: BaseShapeKind = switch shape.kind {
        case .box: .box
        case .bevelledBox: .bevelledBox
        case .cylinder: .cylinder
        case .ring: .ring
        case .slab: .slab
        }
        let axis: UInt32 = switch shape.cutAxis {
        case .x: 0
        case .y: 1
        case .z: 2
        }
        self.init(kind: kind, size: Float(shape.size), thickness: Float(shape.thickness),
                  rounding: Float(shape.rounding), cutRadius: Float(shape.cutRadius), cutAxis: axis)
    }
}
