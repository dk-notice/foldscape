import SwiftUI

/// The color wheel in a `ColourSwatch` popover: hue around the circle (red on the right, then
/// clockwise through yellow, green, blue), saturation from the grey centre out to full color at the
/// edge. Drawn at the current brightness, so it shows the colors that can actually be picked.
/// Click or drag anywhere on it; the brightness slider sits under it.
///
/// The position ↔ hue and saturation maths is `HSBColour.setWheelPoint` / `wheelPoint` (tested).
/// One drag is one undo step: `onDrag(true)` when it starts, `onDrag(false)` when it ends.
struct ColourWheel: View {
    @Binding var hsb: HSBColour
    var onDrag: (Bool) -> Void
    var diameter: CGFloat = 180

    @State private var isDragging = false
    /// True while the gesture is live; SwiftUI resets it when a drag ends *or is cancelled*, so a
    /// cancelled drag (no `onEnded`) still closes its undo step.
    @GestureState private var gestureIsLive = false

    var body: some View {
        ZStack {
            // Hue around the circle, at the current brightness. sRGB values, like `HSBColour`.
            Circle().fill(AngularGradient(colors: hueStops, center: .center))
            // Saturation: the grey of that brightness in the middle, fading out towards the edge.
            // Mixing grey and full hue in sRGB values is exactly HSB's saturation, so every point
            // shows the color it picks.
            Circle().fill(RadialGradient(colors: [grey, grey.opacity(0)], center: .center,
                                         startRadius: 0, endRadius: diameter / 2))
            Circle().strokeBorder(.secondary.opacity(0.5))
            knob
        }
        .frame(width: diameter, height: diameter)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0)
            .updating($gestureIsLive) { _, live, _ in live = true }
            .onChanged { drag in
                if !isDragging {
                    isDragging = true
                    onDrag(true)
                }
                let radius = diameter / 2
                hsb.setWheelPoint(SIMD2((drag.location.x - radius) / radius, (drag.location.y - radius) / radius))
            }
            .onEnded { _ in endDrag() })
        .onChange(of: gestureIsLive) { if !gestureIsLive { endDrag() } }
        .accessibilityLabel("Hue and saturation")
        .accessibilityValue("Hue \(Int((hsb.hue * 360).rounded())) degrees, saturation \(Int((hsb.saturation * 100).rounded())) percent")
    }

    private func endDrag() {
        guard isDragging else { return }
        isDragging = false
        onDrag(false)
    }

    /// A ring at the current hue and saturation, white with a dark edge so it shows on any color.
    private var knob: some View {
        let point = hsb.wheelPoint * Double(diameter / 2)
        return Circle()
            .strokeBorder(.white, lineWidth: 2)
            .background { Circle().strokeBorder(.black.opacity(0.5), lineWidth: 3.5) }
            .frame(width: 14, height: 14)
            .offset(x: point.x, y: point.y)
            .allowsHitTesting(false)
    }

    /// Red, yellow, green, cyan, blue, magenta and back to red, at the current brightness. An angular
    /// gradient starts on the right and goes clockwise, the same way `HSBColour.wheelPoint` measures hue.
    private var hueStops: [Color] {
        (0...12).map { Color(hue: Double($0) / 12, saturation: 1, brightness: hsb.brightness) }
    }

    private var grey: Color { Color(hue: 0, saturation: 0, brightness: hsb.brightness) }
}
