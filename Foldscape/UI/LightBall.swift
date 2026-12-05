import SwiftUI

/// The light ball (step 21b, after the one in gpucaster-mac's `LightControls.mm`; every light from
/// step 23b): a ball standing for the scene as the camera sees it, one dot per light in its colour.
/// A solid dot lights the side we see; a hollow ring shines from behind the scene, towards the
/// camera. A headlight is a small diamond in the middle: it travels with the camera and can't be dragged.
/// The light the Light tab shows has a white ring around its dot.
///
/// - Press a dot: its light is picked (`AppState.selectedLight`); drag it and the light follows,
///   staying on its side (front or behind) for the whole drag.
/// - Press anywhere else on the ball: the picked light jumps there, on its side, and can be dragged on.
/// - Double-click a dot: its light flips between the front and behind (`AppState.flipLight`).
///
/// A dot's position is `Light.inView`: (x, y) on the ball, z the side. A drag goes through
/// `movingLighting` like a light drag in the picture, so only the ball and the picture redraw while
/// it lasts, and it's one undo step ("Move Sun", "Move Light") when it ends.
struct LightBall: View {
    /// The tooltip of the ball's row (Lights section), which covers the ball too.
    static let help = "Where each light shines from, as the camera sees the scene. Drag a dot to move its light; double-click it to flip it front to back."
    let state: AppState
    var diameter: CGFloat = 132

    /// The light this ball drags and where it is; nil when not dragging. The scene's light isn't
    /// observed mid-drag (`movingLighting`), so the ball keeps its own copy.
    @State private var dragged: Drag?
    /// The press was used up (a double-click's second half, or a headlight picked): the rest of it
    /// moves nothing.
    @State private var pressIsUsedUp = false
    /// Where the press landed relative to the dot's centre, so grabbing the dot off-centre
    /// doesn't make it jump under the pointer.
    @State private var grabOffset = CGSize.zero
    /// Where the current press landed.
    @State private var pressedAt = CGPoint.zero
    /// When the last click on a dot (no drag) ended, where it was pressed and whose dot it was,
    /// to tell a double-click.
    @State private var lastDotClick: (time: Date, at: CGPoint, light: LightChoice)?
    /// True while the gesture is live; SwiftUI resets it when a drag ends *or is cancelled*, so a
    /// cancelled drag still commits (as in `ColourWheel`).
    @GestureState private var gestureIsLive = false

    /// The ball's radius; the 12-point margin leaves room for a dot on the rim.
    private var radius: CGFloat { diameter / 2 - 12 }
    private var centre: CGPoint { CGPoint(x: diameter / 2, y: diameter / 2) }
    private static let dotRadius: CGFloat = 6
    /// How near a dot a press must be to grab it.
    private static let grabDistance: CGFloat = 13

    /// One light as the ball draws it.
    private struct Dot {
        let light: LightChoice
        let inView: SIMD3<Double>
        let colour: Color?  // nil: the light is off
        let isHeadlight: Bool
    }

    /// Every light's dot, the shown light's last so it's drawn on top.
    private var dots: [Dot] {
        let lighting = state.scene.lighting
        let camera = state.scene.camera
        let shown = state.shownLight
        let dots = lighting.choices.compactMap { choice -> Dot? in
            guard let light = lighting.light(choice) else { return nil }
            let inView = dragged?.light == choice ? dragged!.inView : light.inView(of: camera)
            return Dot(light: choice, inView: inView, colour: Self.colour(of: light),
                       isHeadlight: light.kind == .headlight)
        }
        return dots.filter { $0.light != shown } + dots.filter { $0.light == shown }
    }

    /// The light's colour at full strength (brightness is a separate number); nil when it's off.
    private static func colour(of light: Light) -> Color? {
        let strongest = light.colour.max()
        guard light.brightness > 0, strongest >= 0.002 else { return nil }
        let c = light.colour / strongest
        return Color(.sRGBLinear, red: c.x, green: c.y, blue: c.z)
    }

    /// One drag of a light on the ball: where it is, in the camera's terms (`Light.inView`), and
    /// the side it stays on, decided once at the press. Reading the side again from the last
    /// position's depth lost it at the rim, where the depth is −0 and `< 0` calls that the front.
    struct Drag {
        let light: LightChoice
        /// 1: lights the side we see; −1: shines from behind the scene.
        let side: Double
        private(set) var inView: SIMD3<Double>

        /// How far inside the rim a drag past it is held: half a degree short of side-on, so a
        /// light let go there still has a side when the next drag reads it back from the scene.
        static let rimHold = cos(0.5 * Double.pi / 180)

        init(_ light: LightChoice, from inView: SIMD3<Double>) {
            self.light = light
            self.side = inView.z < 0 ? -1 : 1
            self.inView = inView
        }

        /// Puts the light under (x, y) on a ball of radius 1, up positive, on the drag's side.
        /// Past the rim it's held just inside it.
        mutating func move(toX x: Double, y: Double) {
            var x = x, y = y
            let length = hypot(x, y)
            if length > Self.rimHold { x *= Self.rimHold / length; y *= Self.rimHold / length }
            inView = SIMD3(x, y, side * (max(0, 1 - x * x - y * y)).squareRoot())
        }
    }

    private func point(for inView: SIMD3<Double>) -> CGPoint {
        CGPoint(x: centre.x + inView.x * radius, y: centre.y - inView.y * radius)
    }

    var body: some View {
        ZStack {
            ball
            ForEach(dots, id: \.light) { dotView($0) }
        }
        .frame(width: diameter, height: diameter)
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 0)
            .updating($gestureIsLive) { _, live, _ in live = true }
            .onChanged(dragChanged)
            .onEnded { _ in endDrag() })
        .onChange(of: gestureIsLive) { if !gestureIsLive { endDrag() } }
        .accessibilityElement()
        .accessibilityLabel("Light directions")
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

    /// A light's dot; grey and smaller when the light is off.
    private func dotView(_ dot: Dot) -> some View {
        let shown = dot.colour ?? Color(white: 0.35)
        let r = dot.colour == nil ? 3.5 : Self.dotRadius
        let isPicked = dot.light == state.shownLight
        return ZStack {
            if dot.isHeadlight {
                Rectangle().fill(shown).strokeBorder(.black.opacity(0.5))
                    .rotationEffect(.degrees(45)).frame(width: 1.3 * r, height: 1.3 * r)
            } else if dot.inView.z < 0 {
                Circle().fill(.black.opacity(0.35)).strokeBorder(shown, lineWidth: 2.5)
            } else {
                Circle().fill(shown).strokeBorder(.black.opacity(0.5), lineWidth: 1)
            }
            if isPicked {
                // A dark gap, then a white ring: it stays apart from a white dot.
                Circle().strokeBorder(.black.opacity(0.6), lineWidth: 2.5).frame(width: 2 * r + 7, height: 2 * r + 7)
                Circle().strokeBorder(.white, lineWidth: 1.5).frame(width: 2 * r + 10, height: 2 * r + 10)
            }
        }
        .frame(width: 2 * r, height: 2 * r)
        .position(point(for: dot.inView))
        .allowsHitTesting(false)
    }

    /// The dot under a press: the shown light's if it's in reach, else the nearest in reach.
    private func dot(at location: CGPoint) -> Dot? {
        func distance(_ dot: Dot) -> CGFloat {
            let at = point(for: dot.inView)
            return hypot(location.x - at.x, location.y - at.y)
        }
        let inReach = dots.filter { distance($0) <= Self.grabDistance }
        return inReach.first { $0.light == state.shownLight } ?? inReach.min { distance($0) < distance($1) }
    }

    private func dragChanged(_ drag: DragGesture.Value) {
        if pressIsUsedUp { return }
        if dragged == nil {
            // The press. A half-typed angle is sent first, so it can't land on top of the drag.
            FileMenu.endTyping()
            pressedAt = drag.startLocation
            let lighting = state.scene.lighting
            if let hit = dot(at: drag.startLocation) {
                state.selectedLight = hit.light
                if let last = lastDotClick, last.light == hit.light,
                   Date.now.timeIntervalSince(last.time) <= NSEvent.doubleClickInterval,
                   hypot(drag.startLocation.x - last.at.x, drag.startLocation.y - last.at.y) <= 4 {
                    lastDotClick = nil
                    pressIsUsedUp = true
                    FileMenu.afterEditing { state.flipLight(hit.light) }
                    return
                }
                if hit.isHeadlight {
                    pressIsUsedUp = true
                    return
                }
                let at = point(for: hit.inView)
                dragged = Drag(hit.light, from: hit.inView)
                grabOffset = CGSize(width: drag.startLocation.x - at.x, height: drag.startLocation.y - at.y)
                return  // a press on a dot moves nothing until the mouse moves
            }
            // Off every dot: the shown light jumps here, if it's one that can move.
            let shown = state.shownLight
            guard let light = lighting.light(shown), light.kind == .directional else {
                pressIsUsedUp = true
                return
            }
            dragged = Drag(shown, from: light.inView(of: state.scene.camera))
            grabOffset = .zero
        }
        guard var current = dragged else { return }
        let location = CGPoint(x: drag.location.x - grabOffset.width, y: drag.location.y - grabOffset.height)
        current.move(toX: (location.x - centre.x) / radius, y: (centre.y - location.y) / radius)
        dragged = current
        state.placeLight(current.light, inView: current.inView)
    }

    private func endDrag() {
        pressIsUsedUp = false
        guard let ended = dragged else { return }
        dragged = nil
        // A press and release on a dot without moving it: maybe the first half of a double-click.
        guard state.movingLighting != nil else {
            lastDotClick = (.now, pressedAt, ended.light)
            return
        }
        lastDotClick = nil
        FileMenu.afterEditing { state.commitMovingLight() }
    }

    private var accessibilityText: String {
        let lighting = state.scene.lighting
        let camera = state.scene.camera
        return lighting.choices.map { lighting.describe($0, seenFrom: camera) }.joined(separator: "; ")
    }
}
