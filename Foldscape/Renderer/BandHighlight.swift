import Foundation

/// What the present pass needs to light up the part of the fractal one gradient stop colours
/// (step 70b-2): how to turn a driver value into a place along the ramp (the material's Wrap or
/// Clamp mapping), and the stop's weight at each place, as a table.
///
/// A table from the CPU's `GradientRamp`, which tests hold to the shader's ramp, instead of a
/// second copy of the ramp's maths in the present pass. 1024 entries, read with blending between
/// them: a band's edge lands within a thousandth of the ramp of where the colours change.
nonisolated struct BandHighlight: Equatable {
    static let tableSize = 1024

    /// The stop's weight (0…255) at `(index + 0.5) / tableSize` along the ramp.
    let weights: [UInt8]
    let isClamped: Bool
    let minimum: Float
    let maximum: Float
    let repeats: Float
    let offset: Float

    /// Nil when the material has no such stop.
    init?(material: Material, stop: Int) {
        let material = material.clamped()
        guard stop >= 0, stop < material.gradientCount else { return nil }
        let ramp = GradientRamp(material)
        weights = (0..<Self.tableSize).map { index in
            let u = (Double(index) + 0.5) / Double(Self.tableSize)
            return UInt8((ramp.weight(ofStop: stop, at: u) * 255).rounded().clamped(to: 0...255))
        }
        isClamped = material.gradientClamp
        minimum = Float(material.gradientMin)
        maximum = Float(material.gradientMax)
        repeats = Float(material.gradientRepeat)
        offset = Float(material.gradientOffset)
    }
}
