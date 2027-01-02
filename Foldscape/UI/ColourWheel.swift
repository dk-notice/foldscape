import SwiftUI

/// The color wheel in a `ColourSwatch` popover: hue around the circle (red on the right, then
/// clockwise through yellow, green, blue), saturation from the grey centre out to full color at the
/// edge. Drawn at the current brightness, so it shows the colors that can actually be picked.
/// Click or drag anywhere on it; the brightness slider sits under it.
///
/// The position ↔ hue and saturation maths is `HSBColour.setWheelPoint` / `wheelPoint` (tested).
/// One drag is one undo step: `onDrag(true)` when it starts, `onDrag(false)` when it ends
/// (`EditDrag` says when, as for every bar of the inspector).
struct ColourWheel: View {
    @Binding var hsb: HSBColour
    var onDrag: (Bool) -> Void
    var diameter: CGFloat = 180

    /// The drag in progress, out of SwiftUI's sight: only the color itself redraws at mouse rate.
    @State private var drag = Drag()

    private final class Drag {
        var edit = EditDrag()
        /// Where the pointer is now, in the wheel's own measure (`HSBColour.setWheelPoint`),
        /// for a drag that waited for a typed number to land.
        var point = SIMD2<Double>(0, 0)
    }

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
            .onChanged { gesture in
                let radius = diameter / 2
                drag.point = SIMD2((gesture.location.x - radius) / radius, (gesture.location.y - radius) / radius)
                switch drag.edit.moved(isTyping: FileMenu.isTyping, drops: DroppedEditDrags.count) {
                case .open:
                    onDrag(true)
                    apply()
                case .waitForTyping:
                    // An H, S or B being typed in the popover lands first, as its own undo
                    // step; the wheel then sets hue and saturation over it.
                    FileMenu.afterEditing {
                        let after = drag.edit.typingLanded(drops: DroppedEditDrags.count)
                        guard after != .calledOff else { return }
                        onDrag(true)
                        apply()
                        // Released during the wait: the step just opened is closed again, here
                        // and in `drag.edit`, or the next drag would find it open.
                        if after == .openThenEnd, drag.edit.viewWentAway() { onDrag(false) }
                    }
                case .underway:
                    if drag.edit.isOpen { apply() }
                case .dropped:
                    // An undo with the button still down dropped this drag: the rest of it
                    // picks nothing, and the popover shows the scene's color again.
                    break
                }
            }
            .onEnded { _ in gestureEnded() })
        .onChange(of: gestureIsLive) { if !gestureIsLive { gestureEnded() } }
        // The popover closed mid-drag or during the wait: no step may open or stay open after it.
        .onDisappear {
            if drag.edit.viewWentAway() { onDrag(false) }
        }
        .accessibilityLabel("Hue and saturation")
        .accessibilityValue("Hue \(Int((hsb.hue * 360).rounded())) degrees, saturation \(Int((hsb.saturation * 100).rounded())) percent")
    }

    private func apply() {
        hsb.setWheelPoint(drag.point)
    }

    /// The gesture ended, or SwiftUI cancelled it.
    private func gestureEnded() {
        if drag.edit.gestureEnded() { onDrag(false) }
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
