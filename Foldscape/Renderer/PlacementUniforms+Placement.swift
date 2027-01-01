import simd

nonisolated extension PlacementUniforms {
    /// The matrix takes a world offset from the middle into the fractal's space: Rᵀ / size, worked
    /// out in Double. Unplaced it is exactly the identity (cos 0 = 1, sin 0 = 0, ÷ 1).
    nonisolated init(_ placement: Placement) {
        let toFractal = Rotation.matrix(degrees: placement.rotation).transpose * (1 / placement.size)
        self.init(toFractal: simd_float3x3(toFractal), position: simd_float3(placement.position),
                  size: Float(placement.size))
    }
}
