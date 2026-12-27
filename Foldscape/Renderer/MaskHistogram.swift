import Foundation
import simd

/// How much of the fractal in view has each value of the Material Mask's pattern (step 70e-2):
/// the driver image's mask values, counted along the span of values the mask's band bar shows,
/// so the band can be dragged onto a peak. Unlike `DriverHistogram`, which sits on the gradient
/// ramp's axis, this one is on the pattern's own raw values: Position, Band width and Feather
/// are values of the pattern.
///
/// Values outside the span are counted apart (`below`, `above`).
nonisolated struct MaskHistogram: Equatable {
    static let binCount = 128

    /// The pattern values the bar runs between.
    let span: ClosedRange<Double>
    private(set) var bins = [Float](repeating: 0, count: binCount)
    private(set) var below: Float = 0
    private(set) var above: Float = 0

    /// `samples`: the driver image's pixels. `span`: the span to count along; nil fits one to
    /// the samples (`span(fitting:source:)`).
    init(samples: [DriverImage.Pixel], source: Material.GradientSource, span: ClosedRange<Double>? = nil) {
        // The fourth number is 1 on the fractal by the shader's own write; anything else is the
        // sky, the ground, or memory no frame has written yet.
        let values = samples.lazy.filter { $0.w == 1 && $0.z.isFinite }.map { Double($0.z) }
        let span = span ?? Self.span(fitting: Array(values), source: source)
        self.span = span
        let length = span.upperBound - span.lowerBound
        for value in values {
            if value < span.lowerBound {
                below += 1
            } else if value > span.upperBound {
                above += 1
            } else {
                let place = length > 0 ? (value - span.lowerBound) / length : 0
                bins[min(Int(place * Double(Self.binCount)), Self.binCount - 1)] += 1
            }
        }
    }

    /// The span the bar shows with nothing to fit it to.
    static let unitSpan: ClosedRange<Double> = 0...1

    /// The patterns whose values never leave 0…1 (`evaluateDriver()` in the shaders): their bar
    /// is always 0…1, so a band keeps its place on it whatever is in view.
    static let unitSources: Set<Material.GradientSource> = [.crease, .curvature, .rim, .veining]

    /// The span of a pattern's values to show for these values in view: 0…1 for a pattern that
    /// stays inside it; for the others (Orbit, Cavity, Strata, Radial, whose values depend on
    /// the shape) the values themselves, but for the outermost half percent at each end (a few
    /// stray pixels would otherwise squeeze everything else into a corner), widened to round
    /// numbers so that a small change of view doesn't move the bar's ends.
    static func span(fitting values: [Double], source: Material.GradientSource) -> ClosedRange<Double> {
        guard !unitSources.contains(source), values.count > 1 else { return unitSpan }
        let sorted = values.sorted()
        let trim = sorted.count / 200
        let low = sorted[trim], high = sorted[sorted.count - 1 - trim]
        guard high - low > 1e-6 else { return (low - 0.5)...(low + 0.5) }
        // A round step about a tenth of the width: 1, 2 or 5 times a power of ten.
        let rough = (high - low) / 10
        let power = pow(10, (log10(rough)).rounded(.down))
        let step = [1.0, 2, 5, 10].map { $0 * power }.first { $0 >= rough } ?? rough
        // Rounded once more: 7 × 0.2 is 1.4000000000000001, and the bar's ends are shown as numbers.
        func tidy(_ value: Double) -> Double { (value * 1e9).rounded() / 1e9 }
        return tidy((low / step).rounded(.down) * step)...tidy((high / step).rounded(.up) * step)
    }

    /// Everything counted: 0 when no fractal is in view.
    var total: Float { bins.reduce(below + above, +) }

    /// Each bin's height for drawing, 0…1: the square root of its share of the tallest, so a
    /// thin vein's few pixels still show beside a broad face's many (as `DriverHistogram`).
    var heights: [Float] {
        guard let tallest = bins.max(), tallest > 0 else { return bins }
        return bins.map { ($0 / tallest).squareRoot() }
    }
}
