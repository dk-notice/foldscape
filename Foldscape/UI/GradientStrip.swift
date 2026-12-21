import SwiftUI

/// A thin bar showing one loop of a gradient as it will blend (`GradientRamp`, the shader's ramp
/// worked out on the CPU), so stops can be judged as a whole. The left and right ends meet: the
/// ramp loops from the last colour back to the first.
struct GradientStrip: View {
    private let ramp: GradientRamp
    private let height: CGFloat
    private let slices: Int

    init(material: Material, height: CGFloat = 14) {
        self.ramp = GradientRamp(material)
        self.height = height
        self.slices = 96
    }

    init(colours: [SIMD3<Double>], height: CGFloat = 12, slices: Int = 48) {
        self.ramp = GradientRamp(colours: colours)
        self.height = height
        self.slices = slices
    }

    var body: some View {
        Canvas { context, size in
            let width = size.width / CGFloat(slices)
            for slice in 0..<slices {
                let c = ramp.colour(at: (Double(slice) + 0.5) / Double(slices))
                // A hair wider than its share, so no seams show between slices.
                let rect = CGRect(x: CGFloat(slice) * width, y: 0, width: width + 0.5, height: size.height)
                context.fill(Path(rect), with: .color(Color(.sRGBLinear, red: c.x, green: c.y, blue: c.z)))
            }
        }
        .frame(height: height)
        .clipShape(.rect(cornerRadius: 4))
        .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(.secondary.opacity(0.5)) }
        .accessibilityLabel("Gradient preview")
    }
}
