import Foundation
import simd

extension FractalUniforms {
    /// The GPU's float copy of the fractal settings, rotations turned into matrices.
    /// The two counts (iterations, planes) aren't here: they're function constants, chosen
    /// with the pipeline. Unused plane slots stay zero.
    nonisolated init(_ fractal: Fractal) {
        self.init()
        withUnsafeMutableBytes(of: &planes) { slots in
            let normals = slots.bindMemory(to: simd_float3.self)
            for (index, plane) in fractal.planes.prefix(normals.count).enumerated() {
                normals[index] = simd_float3(plane.normal)
            }
        }
        preTransform = FractalTransformUniforms(fractal.preTransform)
        postTransform = FractalTransformUniforms(fractal.postTransform)
        centre = simd_float3(fractal.centre)
        scale = Float(fractal.scale)
        shapeSize = Float(fractal.shapeSize)
        foldPasses = UInt32(fractal.foldPasses.clamped(to: Fractal.foldPassRange))
    }
}

extension FractalTransformUniforms {
    nonisolated init(_ transform: FractalTransform) {
        let m = Self.rotationMatrix(degrees: transform.rotation)
        self.init(rotation: simd_float3x3(columns: (simd_float3(m.columns.0),
                                                    simd_float3(m.columns.1),
                                                    simd_float3(m.columns.2))),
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
