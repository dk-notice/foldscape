import SwiftUI

/// A thin bar showing one loop of the material's gradient as it will blend (`GradientRamp`,
/// the shader's ramp worked out on the CPU), so five swatches can be judged as a whole. The left
/// and right ends meet: the ramp loops from the last colour back to the first.
struct GradientStrip: View {
    let material: Material

    var body: some View {
        Canvas { context, size in
            let slices = 96
            let width = size.width / CGFloat(slices)
            let ramp = GradientRamp(material)
            for slice in 0..<slices {
                let c = ramp.colour(at: (Double(slice) + 0.5) / Double(slices))
                // A hair wider than its share, so no seams show between slices.
                let rect = CGRect(x: CGFloat(slice) * width, y: 0, width: width + 0.5, height: size.height)
                context.fill(Path(rect), with: .color(Color(.sRGBLinear, red: c.x, green: c.y, blue: c.z)))
            }
        }
        .frame(height: 14)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.secondary.opacity(0.5)))
        .accessibilityLabel("Gradient preview")
    }
}
