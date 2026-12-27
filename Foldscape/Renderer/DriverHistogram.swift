import Foundation
import simd

/// How much of the fractal in view each part of the gradient ramp colours (step 70b-2): the
/// driver image's values, each put where it lands along the ramp's bar, so a peak stands over
/// the stops that colour that much of the picture. Each pixel counts by the gradient's share of
/// its colour, so a patch under Upward Tint counts for less.
///
/// In Clamp mode, values below Min and above Max are counted apart (`below`, `above`): the first
/// and last stops colour them, and piled into the end bins they would flatten everything between.
nonisolated struct DriverHistogram: Equatable {
    static let binCount = 128

    private(set) var bins = [Float](repeating: 0, count: binCount)
    private(set) var below: Float = 0
    private(set) var above: Float = 0

    /// `samples`: (driver, share) pairs from the driver image; `material`: the gradient's mapping.
    init(samples: some Sequence<SIMD2<Float>>, material: Material) {
        let material = material.clamped()
        // A share is 0…1 by the shader's own clamp; anything else is memory no frame has
        // written yet (a new image, read before its first sample is done), and counts for nothing.
        for sample in samples where sample.y > 0 && sample.y <= 1 && sample.x.isFinite {
            let place = GradientRamp.barPosition(ofDriver: Double(sample.x), material: material)
            switch place.side {
            case -1: below += sample.y
            case 1: above += sample.y
            default: bins[min(Int(place.u * Double(Self.binCount)), Self.binCount - 1)] += sample.y
            }
        }
    }

    /// Everything counted: 0 when no fractal coloured by the gradient is in view.
    var total: Float { bins.reduce(below + above, +) }

    /// Each bin's height for drawing, 0…1, and the two Clamp end caps on the same scale (they may
    /// pass 1; draw them clipped). The square root of each share, so a thin crease's few pixels
    /// still show beside a broad face's many; the tallest bin is 1.
    var heights: (bins: [Float], below: Float, above: Float) {
        guard let tallest = bins.max(), tallest > 0 else {
            let caps = max(below, above)
            return (bins, caps > 0 ? below / caps : 0, caps > 0 ? above / caps : 0)
        }
        func height(_ count: Float) -> Float { (count / tallest).squareRoot() }
        return (bins.map(height), height(below), height(above))
    }
}
