import simd

nonisolated extension Material {
    /// The gradient's colour at `u`, as the shader works it out (`gradientColour()` in
    /// PathTracer.h): u 0…1 runs through the colours in order and back to the first, so repeats
    /// join without a seam; each step eases in and out (smoothstep) and blends in Oklab. Values
    /// outside 0…1 wrap. Used for the inspector's preview strip and by tests.
    func gradientColour(at u: Double) -> SIMD3<Double> {
        let material = clamped()
        let count = material.gradientCount
        let x = (u - u.rounded(.down)) * Double(count)
        let i = Int(x.rounded(.down)) % count
        let j = (i + 1) % count
        let f = x - x.rounded(.down)
        let eased = f * f * (3 - 2 * f)
        let a = Oklab.fromLinear(material.gradientColours[i]), b = Oklab.fromLinear(material.gradientColours[j])
        return simd_max(Oklab.toLinear(a + (b - a) * eased), .zero)
    }
}
