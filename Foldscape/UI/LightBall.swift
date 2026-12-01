import SwiftUI

/// The light ball (step 21b, after the one in gpucaster-mac's `LightControls.mm`): a ball standing
/// for the scene as the camera sees it, with the sun as a dot on it. A solid dot lights the side we
/// see; a hollow ring shines from behind the scene, towards the camera.
///
/// - Drag the dot: the sun follows it and stays on its side (front or behind) for the whole drag.
/// - Press anywhere else on the ball: the sun jumps there, on the side it was on, and can be dragged on.
/// - Double-click the dot: the sun flips between the front and behind (`AppState.flipSun`).
///
/// The dot's position is `Lighting.sunInView`: (x, y) on the ball, z the side. A drag goes through
/// `movingLighting` like a sun drag in the picture, so only the ball and the picture redraw while it
/// lasts, and it's one undo step ("Move Sun") when it ends.
struct LightBall: View {
    let state: AppState
    var diameter: CGFloat = 132

    /// The sun while this ball drags it, in the camera's terms; nil when not dragging. The scene's
    /// light isn't observed mid-drag (`movingLighting`), so the ball keeps its own copy to draw.
    @State private var dragged: SIMD3<Double>?
    /// The press was a double-click's second half, already acted on: the rest of it moves nothing.
    @State private var pressIsUsedUp = false
    /// Where the press landed relative to the dot's centre, so grabbing the dot off-centre
    /// doesn't make it jump under the pointer.
    @State private var grabOffset = CGSize.zero
    /// Where the current press landed.
    @State private var pressedAt = CGPoint.zero
    /// When the last click on the dot (no drag) ended and where it was pressed, to tell a double-click.
    @State private var lastDotClick: (time: Date, at: CGPoint)?
    /// True while the gesture is live; SwiftUI resets it when a drag ends *or is cancelled*, so a
    /// cancelled drag still commits (as in `ColourWheel`).
    @GestureState private var gestureIsLive = false

    /// The ball's radius; the 12-point margin leaves room for a dot on the rim.
    private var radius: CGFloat { diameter / 2 - 12 }
    private var centre: CGPoint { CGPoint(x: diameter / 2, y: diameter / 2) }
    private static let dotRadius: CGFloat = 6
    /// How near the dot a press must be to grab it.
    private static let grabDistance: CGFloat = 13

    private var sun: SIMD3<Double> {
        dragged ?? state.scene.lighting.sunInView(of: state.scene.camera)
    }

    private func point(for inView: SIMD3<Double>) -> CGPoint {
        CGPoint(x: centre.x + inView.x * radius, y: centre.y - inView.y * radius)
    }

    var body: some View {
        ZStack {
            ball
            dot
        }
        .frame(width: diameter, height: diameter)
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 0)
            .updating($gestureIsLive) { _, live, _ in live = true }
            .onChanged(dragChanged)
            .onEnded { _ in endDrag() })
        .onChange(of: gestureIsLive) { if !gestureIsLive { endDrag() } }
        .help("Where the sun shines from, as the camera sees the scene. Drag the dot to move it; a hollow ring shines from behind. Double-click the dot to flip it front to back.")
        .accessibilityElement()
        .accessibilityLabel("Sun direction")
        .accessibilityValue(accessibilityText)
    }

    /// A grey ball, lit from the upper left so it reads as a sphere.
    private var ball: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(white: 0.42), Color(white: 0.13)],
                                 center: UnitPoint(x: 0.32, y: 0.3), startRadius: 0, endRadius: radius * 1.4))
            .overlay { Circle().strokeBorder(.white.opacity(0.25)) }
            .frame(width: 2 * radius, height: 2 * radius)
    }

    /// The sun in its own colour, at full strength (brightness is a separate number); grey and
    /// smaller when the sun is off.
    private var dot: some View {
        let lighting = state.scene.lighting
        let colour = lighting.sunColour
        let strongest = colour.max()
        let isOff = lighting.sunBrightness <= 0 || strongest < 0.002
        let shown = isOff ? Color(white: 0.35)
            : Color(.sRGBLinear, red: colour.x / strongest, green: colour.y / strongest, blue: colour.z / strongest)
        let r = isOff ? 3.5 : Self.dotRadius
        let behind = sun.z < 0
        let at = point(for: sun)
        return ZStack {
            if behind {
                Circle().fill(.black.opacity(0.35))
                Circle().strokeBorder(shown, lineWidth: 2.5)
            } else {
                Circle().fill(shown)
                Circle().strokeBorder(.black.opacity(0.5), lineWidth: 1)
            }
        }
        .frame(width: 2 * r, height: 2 * r)
        .position(at)
        .allowsHitTesting(false)
    }

    private func dragChanged(_ drag: DragGesture.Value) {
        if pressIsUsedUp { return }
        if dragged == nil {
            // The press. A half-typed angle is sent first, so it can't land on top of the drag.
            // Then compare with what's shown now, before any drag of ours.
            FileMenu.endTyping()
            let start = state.scene.lighting.sunInView(of: state.scene.camera)
            let dotAt = point(for: start)
            let onDot = hypot(drag.startLocation.x - dotAt.x, drag.startLocation.y - dotAt.y) <= Self.grabDistance
            pressedAt = drag.startLocation
            if onDot, let last = lastDotClick,
               Date.now.timeIntervalSince(last.time) <= NSEvent.doubleClickInterval,
               hypot(drag.startLocation.x - last.at.x, drag.startLocation.y - last.at.y) <= 4 {
                lastDotClick = nil
                pressIsUsedUp = true
                FileMenu.afterEditing { state.flipSun() }
                return
            }
            dragged = start
            grabOffset = onDot ? CGSize(width: drag.startLocation.x - dotAt.x, height: drag.startLocation.y - dotAt.y) : .zero
            if onDot { return }  // a press on the dot moves nothing until the mouse moves
        }
        guard let side = dragged else { return }
        moveSun(to: CGPoint(x: drag.location.x - grabOffset.width, y: drag.location.y - grabOffset.height),
                keepingSide: side.z < 0 ? -1 : 1)
    }

    /// Puts the sun under `location`, on the front (`side` 1) or the back (−1). Outside the ball
    /// it's held at the rim, where the sun is side-on.
    private func moveSun(to location: CGPoint, keepingSide side: Double) {
        var x = (location.x - centre.x) / radius
        var y = (centre.y - location.y) / radius
        let length = hypot(x, y)
        if length > 1 { x /= length; y /= length }
        let inView = SIMD3(x, y, side * (max(0, 1 - x * x - y * y)).squareRoot())
        dragged = inView
        state.placeSun(inView: inView)
    }

    private func endDrag() {
        pressIsUsedUp = false
        guard dragged != nil else { return }
        dragged = nil
        // A press and release on the dot without moving it: maybe the first half of a double-click.
        guard state.movingLighting != nil else {
            lastDotClick = (.now, pressedAt)
            return
        }
        lastDotClick = nil
        FileMenu.afterEditing { state.commitMovingSun() }
    }

    private var accessibilityText: String {
        let lighting = state.scene.lighting
        let side = sun.z < 0 ? "shining from behind" : "lighting the front"
        return "Azimuth \(Int(lighting.sunAzimuth.rounded())) degrees, elevation \(Int(lighting.sunElevation.rounded())) degrees, \(side)"
    }
}
