import CoreGraphics
import simd
import SwiftUI

/// The light ball (step 21b, after the one in gpucaster-mac's `LightControls.mm`; every light from
/// step 23b; live-lit spherical shading in step 52c): a ball standing for the scene as the camera
/// sees it, shaded live by every active light and the sky tint, with one dot per light in its color.
/// A solid dot lights the side we see; a hollow ring shines from behind the scene, towards the
/// camera. A headlight is a small diamond in the middle: it travels with the camera and can't be dragged.
/// The light the Light tab shows has a white ring around its dot.
///
/// - Press a dot: its light is picked (`ViewportState.selectedLight`); drag it and the light follows,
///   staying on its side (front or behind) for the whole drag.
/// - Press anywhere else on the ball: the picked light jumps there, on its side, and can be dragged on.
/// - Double-click a dot: its light flips between the front and behind (`AppState.flipLight`).
///
/// A dot's position is `Light.inView`: (x, y) on the ball, z the side. A drag goes through
/// `movingLighting` like a light drag in the picture, so only the ball and the picture redraw while
/// it lasts, and it's one undo step ("Move Sun", "Move Light") when it ends.
struct LightBall: View {
    /// The tooltip of the ball's row (Lights section), which covers the ball too.
    static let help = "Where each light shines from, as the camera sees the scene. Drag a dot to move its light; click Front or Rim (or double-click a dot) to flip it front to back."
    let state: AppState
    var diameter: CGFloat = 132

    /// The light this ball drags and where it is; nil when not dragging. The scene's light isn't
    /// observed mid-drag (`movingLighting`), so the ball keeps its own copy.
    @State private var dragged: Drag?
    /// `AppState.pictureDragDiscards` at the press: once it differs, an undo has dropped this drag.
    @State private var discardsAtPress = 0
    /// `dragged`, unless an undo dropped it: the dot then shows the scene's light again.
    private var liveDrag: Drag? { state.pictureDragDiscards == discardsAtPress ? dragged : nil }
    /// The press was used up (a double-click's second half, or a headlight picked): the rest of it
    /// moves nothing.
    @State private var pressIsUsedUp = false
    /// Where the press landed relative to the dot's centre, so grabbing the dot off-centre
    /// doesn't make it jump under the pointer.
    @State private var grabOffset = CGSize.zero
    /// Where the current press landed.
    @State private var pressedAt = CGPoint.zero
    /// Holds a press back for one turn while a number box is being typed in (`dragChanged`).
    @State private var typingHandoff = TypingHandoff()
    /// The mouse came up while the press was still held back: it ends as soon as it has begun.
    @State private var releasedWhileWaiting = false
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

    /// Pure-Swift spherical shading for the light ball: evaluates Lambert diffuse, soft specular,
    /// grazing back-rim glow for rim lights (`inView.z < 0`), and sky hemisphere ambient (with
    /// the sky's Below color under the ball's middle) in camera
    /// view space. Keeps `LightBall` free of Metal/Renderer imports and directly unit-testable.
    nonisolated struct Shading: Equatable {
        struct LightInput: Equatable {
            var inView: SIMD3<Double>
            var colour: SIMD3<Double>
            var brightness: Double
            var isHeadlight: Bool
        }

        var lights: [LightInput]
        var skyHorizon: SIMD3<Double>
        var skyZenith: SIMD3<Double>
        /// The sky's color under the horizon and how far it is taken there (step 85).
        var skyBelow: SIMD3<Double>
        var skyBelowAmount: Double
        var skyBrightness: Double

        /// `SkyBelowFade` in PathTracer.h: how far under the horizon (in the direction's height)
        /// the sky has fully taken its Below color, about 6°.
        static let skyBelowFade = 0.1

        /// Evaluates sRGB `(r, g, b)` in `0...1` at normalized sphere point `(x, y)` (`x² + y² <= 1`),
        /// where `+x` is right, `+y` is up, and `+z` faces the camera.
        func srgbColour(atX x: Double, y: Double) -> SIMD3<Double> {
            let r2 = x * x + y * y
            let clampedR2 = min(1.0, r2)
            let nx: Double
            let ny: Double
            if r2 > 1.0 {
                let inv = 1.0 / r2.squareRoot()
                nx = x * inv
                ny = y * inv
            } else {
                nx = x
                ny = y
            }
            let nz = max(0.0, 1.0 - clampedR2).squareRoot()
            let normal = SIMD3<Double>(nx, ny, nz)

            // Sky hemisphere ambient (horizon near equator/below, zenith overhead) plus a faint
            // darkroom floor so the sphere outline stays legible even on Pure Black with lights off.
            let upT = (ny * 0.5 + 0.5).clamped(to: 0...1)
            var sky = skyHorizon * (1.0 - upT) + skyZenith * upT
            // Under the horizon the sky goes to its Below color by that color's amount, as
            // `sky()` in PathTracer.h takes it there: all of it from `skyBelowFade` down.
            if skyBelowAmount > 0, ny < 0 {
                let t = (-ny / Self.skyBelowFade).clamped(to: 0...1)
                let share = skyBelowAmount.clamped(to: 0...1) * t * t * (3 - 2 * t)  // smoothstep
                sky = sky * (1.0 - share) + skyBelow * share
            }
            let skyTint = sky.clampedComponents(to: 0...1)
            let skyFactor = min(max(0.0, skyBrightness), 4.0) * 0.42
            let darkFloor = 0.008 * (0.55 + 0.45 * nz)
            var radiance = skyTint * skyFactor + SIMD3<Double>(repeating: darkFloor)

            let albedo = 0.58
            let fresnel = pow(max(0.0, 1.0 - nz), 3.0)

            for light in lights {
                guard light.brightness > 0 else { continue }
                let colour = light.colour.clampedComponents(to: 0...1)
                guard colour.max() >= 0.001 else { continue }
                let strength = min(light.brightness, 8.0) / 2.2

                if light.isHeadlight {
                    let diffuse = albedo * nz
                    let spec = 0.14 * pow(nz, 12.0)
                    radiance += colour * (strength * 0.75 * (diffuse + spec))
                } else {
                    let len = (light.inView * light.inView).sum().squareRoot()
                    guard len > 1e-9 else { continue }
                    let dir = light.inView / len

                    let ndotl = max(0.0, (normal * dir).sum())
                    let diffuse = albedo * ndotl

                    // Blinn-Phong soft highlight toward camera (0, 0, 1).
                    var spec = 0.0
                    if ndotl > 0 {
                        let halfVec = dir + SIMD3<Double>(0, 0, 1)
                        let halfLen = (halfVec * halfVec).sum().squareRoot()
                        if halfLen > 1e-9 {
                            let ndoth = max(0.0, (normal * (halfVec / halfLen)).sum())
                            spec = 0.22 * pow(ndoth, 22.0)
                        }
                    }

                    // Grazing back-rim glow so lights behind the shape (including directly behind)
                    // clearly trace a rim crescent along the sphere silhouette.
                    var rim = 0.0
                    if dir.z < 0 {
                        let behindness = -dir.z
                        let xyLen = hypot(dir.x, dir.y)
                        let sideBias: Double
                        if xyLen > 0.05 {
                            let align = max(0.0, (nx * dir.x + ny * dir.y) / xyLen)
                            sideBias = 0.35 + 0.65 * align
                        } else {
                            sideBias = 1.0
                        }
                        rim = 0.55 * behindness * fresnel * sideBias
                    }

                    radiance += colour * (strength * (diffuse + spec + rim))
                }
            }

            // Soft Reinhard tone map and sRGB gamma transfer so bright lights keep their hue.
            let mapped = SIMD3<Double>(
                radiance.x / (0.85 + radiance.x),
                radiance.y / (0.85 + radiance.y),
                radiance.z / (0.85 + radiance.z)
            ).clampedComponents(to: 0...1)
            return SIMD3<Double>(
                pow(mapped.x, 1.0 / 2.2),
                pow(mapped.y, 1.0 / 2.2),
                pow(mapped.z, 1.0 / 2.2)
            ).clampedComponents(to: 0...1)
        }

        /// Rasterizes the shaded sphere into a compact sRGB `CGImage` (clipped to a circle by the view).
        func makeImage(size: Int = 96) -> CGImage? {
            guard size > 0 else { return nil }
            var pixels = [UInt8](repeating: 0, count: size * size * 4)
            let inv = 2.0 / Double(size)
            for row in 0..<size {
                let y = 1.0 - (Double(row) + 0.5) * inv
                for col in 0..<size {
                    let x = (Double(col) + 0.5) * inv - 1.0
                    let rgb = srgbColour(atX: x, y: y)
                    let idx = (row * size + col) * 4
                    pixels[idx] = UInt8((rgb.x * 255.0).rounded().clamped(to: 0...255))
                    pixels[idx + 1] = UInt8((rgb.y * 255.0).rounded().clamped(to: 0...255))
                    pixels[idx + 2] = UInt8((rgb.z * 255.0).rounded().clamped(to: 0...255))
                    pixels[idx + 3] = 255
                }
            }
            let data = Data(pixels)
            guard let provider = CGDataProvider(data: data as CFData),
                  let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
            return CGImage(
                width: size,
                height: size,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: size * 4,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
            )
        }
    }

    /// One light as the ball draws it.
    private struct Dot {
        let light: LightChoice
        let inView: SIMD3<Double>
        let colour: Color?  // nil: the light is off
        let kind: Light.Kind
    }

    /// Every light's dot, the shown light's last so it's drawn on top.
    private var dots: [Dot] {
        let lighting = state.scene.lighting
        let camera = state.activeViewportCamera
        let shown = state.shownLight
        let dots = lighting.choices.compactMap { choice -> Dot? in
            guard let light = lighting.light(choice) else { return nil }
            let inView = liveDrag.flatMap { $0.light == choice ? $0.inView : nil } ?? light.inView(of: camera)
            return Dot(light: choice, inView: inView, colour: Self.colour(of: light),
                       kind: light.kind)
        }
        return dots.filter { $0.light != shown } + dots.filter { $0.light == shown }
    }

    /// Shading inputs from the current scene (plus local drag override and Solo state), with zero
    /// `@Observable` writes during drags.
    private var shading: Shading {
        let lighting = state.scene.lighting
        let camera = state.activeViewportCamera
        let solo = state.soloedSource
        let inputs: [Shading.LightInput] = lighting.choices.compactMap { choice in
            if let solo, solo != .light(choice) { return nil }
            guard let light = lighting.light(choice) else { return nil }
            let inView = liveDrag.flatMap { $0.light == choice ? $0.inView : nil } ?? light.inView(of: camera)
            return Shading.LightInput(
                inView: inView,
                colour: light.colour,
                // Soloed, a light shows even when it is switched off (`Lighting.soloed`).
                brightness: solo == nil ? light.effectiveBrightness : light.brightness,
                isHeadlight: light.kind == .headlight
            )
        }
        return Shading(
            lights: inputs,
            skyHorizon: lighting.skyHorizon,
            skyZenith: lighting.skyZenith,
            skyBelow: lighting.skyBelow,
            skyBelowAmount: lighting.skyBelowAmount,
            // Soloed, the sky shows even when it is switched off, as a light does.
            skyBrightness: solo == .sky ? lighting.skyBrightness : solo == nil ? lighting.effectiveSkyBrightness : 0
        )
    }

    /// The light's colour at full strength (brightness is a separate number); nil when it's off.
    private static func colour(of light: Light) -> Color? {
        let strongest = light.colour.max()
        guard light.effectiveBrightness > 0, strongest >= 0.002 else { return nil }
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
            .onChanged { dragChanged($0) }
            .onEnded { _ in endDrag() })
        .onChange(of: gestureIsLive) { if !gestureIsLive { endDrag() } }
        // The ball can go away with the button still down (its tab switched with ⌥⌘1–8, its
        // section closed): no gesture then ends, and the light being moved stayed out of the
        // scene, so later light edits looked dead (`EditDrag.swift`'s rule; the outside
        // review's #22).
        .onDisappear { ballWentAway() }
        .accessibilityElement()
        .accessibilityLabel("Light directions")
        .accessibilityValue(accessibilityText)
    }

    /// Live-lit sphere shaded by the active lights and sky tint, with subtle optical guide hairlines.
    /// `ShadedSphere` is `Equatable` over `Shading`, so dragging unrelated Light-tab sliders (Fog,
    /// Ground, Halo, Bounces) skips re-rasterizing the sphere image.
    private var ball: some View {
        ShadedSphere(shading: shading)
            .equatable()
            .frame(width: 2 * radius, height: 2 * radius)
            .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
    }

    private struct ShadedSphere: View, Equatable {
        let shading: Shading

        var body: some View {
            ZStack {
                if let image = shading.makeImage() {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .interpolation(.high)
                        .clipShape(.circle)
                } else {
                    Circle().fill(Color(white: 0.14))
                }
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    var guides = Path()
                    guides.move(to: CGPoint(x: 0, y: center.y))
                    guides.addLine(to: CGPoint(x: size.width, y: center.y))
                    guides.move(to: CGPoint(x: center.x, y: 0))
                    guides.addLine(to: CGPoint(x: center.x, y: size.height))
                    context.stroke(guides, with: .color(.white.opacity(0.08)), lineWidth: 0.75)
                }
                .clipShape(.circle)
                .allowsHitTesting(false)
                Circle().strokeBorder(.white.opacity(0.22), lineWidth: 1)
            }
        }
    }

    /// A light's dot; grey and smaller when the light is off.
    private func dotView(_ dot: Dot) -> some View {
        let shown = dot.colour ?? Color(white: 0.35)
        let r = dot.colour == nil ? 3.5 : Self.dotRadius
        let isPicked = dot.light == state.shownLight
        return ZStack {
            if dot.kind == .local {
                Circle().strokeBorder(shown.opacity(0.45), lineWidth: 1.5)
                    .frame(width: 2 * r + 4, height: 2 * r + 4)
            }
            if dot.kind == .headlight {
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

    /// `afterWaiting`: the press held back for a typed number, happening now (see below).
    private func dragChanged(_ drag: DragGesture.Value, afterWaiting: Bool = false) {
        if pressIsUsedUp { return }
        if dragged != nil, liveDrag == nil {
            dragged = nil
            pressIsUsedUp = true
            return
        }
        if dragged == nil {
            // The press. A half-typed number lands a turn from now, and the moving light is a copy
            // of the whole lighting: copied before that, it would put the old number back at
            // mouse-up. So the press waits that turn, then happens where it landed: without asking
            // again, or a box that won't let go would hold the press back turn after turn.
            switch afterWaiting ? .start : typingHandoff.request(isTyping: FileMenu.isTyping) {
            case .start: break
            case .waitAndRelease:
                FileMenu.afterEditing {
                    typingHandoff.release()
                    dragChanged(drag, afterWaiting: true)
                    if releasedWhileWaiting {
                        releasedWhileWaiting = false
                        endDrag()
                    }
                }
                return
            case .wait: return
            }
            pressedAt = drag.startLocation
            discardsAtPress = state.pictureDragDiscards
            let lighting = state.scene.lighting
            if let hit = dot(at: drag.startLocation) {
                // After the typed number has gone to the light it was typed for.
                FileMenu.afterEditing { state.viewport.selectedLight = hit.light }
                if let last = lastDotClick, last.light == hit.light,
                   Date.now.timeIntervalSince(last.time) <= NSEvent.doubleClickInterval,
                   hypot(drag.startLocation.x - last.at.x, drag.startLocation.y - last.at.y) <= 4 {
                    lastDotClick = nil
                    pressIsUsedUp = true
                    FileMenu.afterEditing { state.flipLight(hit.light) }
                    return
                }
                if hit.kind == .headlight {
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
            guard let light = lighting.light(shown), light.hasDirection else {
                pressIsUsedUp = true
                return
            }
            dragged = Drag(shown, from: light.inView(of: state.activeViewportCamera))
            grabOffset = .zero
        }
        guard var current = dragged else { return }
        let location = CGPoint(x: drag.location.x - grabOffset.width, y: drag.location.y - grabOffset.height)
        current.move(toX: (location.x - centre.x) / radius, y: (centre.y - location.y) / radius)
        dragged = current
        state.placeLight(current.light, inView: current.inView)
    }

    private func endDrag() {
        if typingHandoff.isWaiting {
            releasedWhileWaiting = true
            return
        }
        pressIsUsedUp = false
        let ended = liveDrag
        dragged = nil
        guard let ended else { return }
        // A press and release on a dot without moving it: maybe the first half of a double-click.
        guard state.movingLighting != nil else {
            lastDotClick = (.now, pressedAt, ended.light)
            return
        }
        lastDotClick = nil
        FileMenu.afterEditing { state.commitMovingLight() }
    }

    /// The ball left the window: a press still waiting for a typed number is called off, and a
    /// light being moved is written into the scene, as at mouse-up.
    private func ballWentAway() {
        typingHandoff = TypingHandoff()
        releasedWhileWaiting = false
        pressIsUsedUp = false
        lastDotClick = nil
        let wasMoving = liveDrag != nil
        dragged = nil
        if wasMoving, state.movingLighting != nil { state.commitMovingLight() }
    }

    private var accessibilityText: String {
        let lighting = state.scene.lighting
        let camera = state.activeViewportCamera
        return lighting.choices.map { lighting.describe($0, seenFrom: camera) }.joined(separator: "; ")
    }
}
