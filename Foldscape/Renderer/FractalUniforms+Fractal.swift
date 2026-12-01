import Foundation
import simd

extension FractalUniforms {
    /// The GPU's float copy of the fractal settings, rotations turned into matrices.
    /// The two counts (iterations, planes) aren't here: they're function constants, chosen
    /// with the pipeline. Unused plane slots stay zero; all `MaxIterations` pre-rotations are
    /// filled, so any iteration count finds its matrices.
    nonisolated init(_ fractal: Fractal) {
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
                let m = FractalTransformUniforms.rotationMatrix(degrees: angles + Double(i) * fractal.rotationStep)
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
    }
}

extension FractalTransformUniforms {
    nonisolated init(_ transform: FractalTransform) {
        self.init(rotation: simd_float3x3(Self.rotationMatrix(degrees: transform.rotation)),
                  translation: simd_float3(transform.translation))
    }

    /// Rotation about z, then y, then x (so the matrix is Rx · Ry · Rz), worked out in Double.
    /// Each axis rotation is anticlockwise looking down that axis towards the origin.
    nonisolated static func rotationMatrix(degrees angles: SIMD3<Double>) -> simd_double3x3 {
        let r = angles * .pi / 180
        let (cx, sx) = (cos(r.x), sin(r.x))
        let (cy, sy) = (cos(r.y), sin(r.y))
        let (cz, sz) = (cos(r.z), sin(r.z))
        // simd matrices are built from columns.
        let aboutX = simd_double3x3(columns: ([1, 0, 0], [0, cx, sx], [0, -sx, cx]))
        let aboutY = simd_double3x3(columns: ([cy, 0, -sy], [0, 1, 0], [sy, 0, cy]))
        let aboutZ = simd_double3x3(columns: ([cz, sz, 0], [-sz, cz, 0], [0, 0, 1]))
        return aboutX * aboutY * aboutZ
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
