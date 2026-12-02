import Foundation
import simd

extension FractalUniforms {
    /// The GPU's float copy of the fractal settings, rotations turned into matrices.
    /// The two counts (iterations, planes) aren't here: they're function constants, chosen
    /// with the pipeline. Unused plane slots stay zero; all `MaxIterations` pre-rotations are
    /// filled, so any iteration count finds its matrices. `placement` stands the shape in the
    /// world (step 23c); the default leaves it where the formula puts it.
    nonisolated init(_ fractal: Fractal, placement: Placement = Placement()) {
        self.init()
        withUnsafeMutableBytes(of: &planes) { slots in
            let normals = slots.bindMemory(to: simd_float3.self)
            for (index, plane) in fractal.planes.prefix(normals.count).enumerated() {
                normals[index] = simd_float3(plane.normal)
            }
        }
        withUnsafeMutableBytes(of: &preRotations) { slots in
            let matrices = slots.bindMemory(to: simd_float3x3.self)
            let angles = fractal.preTransform.rotation
            for i in 0..<matrices.count {
                // i × 0 adds exactly nothing, so without a step every matrix is the
                // pre-transform's, bit for bit as before step 11b.
                let m = Rotation.matrix(degrees: angles + Double(i) * fractal.rotationStep)
                matrices[i] = simd_float3x3(m)
            }
        }
        preShift = simd_float3(fractal.preTransform.translation)
        postTransform = FractalTransformUniforms(fractal.postTransform)
        shiftBetweenFolds = simd_float3(fractal.shiftBetweenFolds)
        centre = simd_float3(fractal.centre)
        scale = Float(fractal.scale)
        foldPasses = UInt32(fractal.foldPasses.clamped(to: Fractal.foldPassRange))
        foldsTwice = fractal.foldsTwice ? 1 : 0
        shape = BaseShapeUniforms(fractal.shape)
        // No morph leaves the second shape zero and the amount 0, so the shader never reads it.
        if let morph = fractal.shapeMorph {
            morphShape = BaseShapeUniforms(morph.shape)
            morphAmount = Float(morph.amount.clamped(to: 0...1))
        }
        self.placement = PlacementUniforms(placement)
    }
}

extension PlacementUniforms {
    /// The matrix takes a world offset from the middle into the fractal's space: Rᵀ / size, worked
    /// out in Double. Unplaced it is exactly the identity (cos 0 = 1, sin 0 = 0, ÷ 1).
    nonisolated init(_ placement: Placement) {
        let toFractal = Rotation.matrix(degrees: placement.rotation).transpose * (1 / placement.size)
        self.init(toFractal: simd_float3x3(toFractal), position: simd_float3(placement.position),
                  size: Float(placement.size))
    }
}

extension FractalTransformUniforms {
    nonisolated init(_ transform: FractalTransform) {
        self.init(rotation: simd_float3x3(Rotation.matrix(degrees: transform.rotation)),
                  translation: simd_float3(transform.translation))
    }
}

extension simd_float3x3 {
    /// A Double matrix rounded to float, column by column.
    nonisolated init(_ m: simd_double3x3) {
        self.init(columns: (simd_float3(m.columns.0), simd_float3(m.columns.1), simd_float3(m.columns.2)))
    }
}

nonisolated extension Fractal {
    /// Whether any megastructure option is in use: a base shape other than the plain box, a
    /// shape morph, a rotation step or the second fold. The renderer then picks pipelines compiled with them
    /// (a function constant: left in for every shape, they made the default scene 25% slower).
    var usesExtendedStack: Bool {
        foldsTwice || rotationStep != .zero
            || shape.kind != .box || shape.rounding != 0 || shape.cutRadius != 0
            || shapeMorph != nil
    }
}
