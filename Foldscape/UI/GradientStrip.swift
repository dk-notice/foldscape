import SwiftUI

/// A thin bar showing a gradient as it will blend (`GradientRamp`, the shader's ramp worked out
/// on the CPU), so stops can be judged as a whole. In Wrap mode the left and right ends meet; in
/// Clamp mode the strip runs from the first color to the last without looping.
struct GradientStrip: View {
    private let ramp: GradientRamp
    private let slices: Int

    init(material: Material) {
        self.ramp = GradientRamp(material)
        self.slices = 96
    }

    init(colours: [SIMD3<Double>], slices: Int) {
        self.ramp = GradientRamp(colours: colours)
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
        .frame(height: 14)
        .clipShape(.rect(cornerRadius: 4))
        .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(.secondary.opacity(0.5)) }
        .accessibilityLabel("Gradient preview")
    }
}
