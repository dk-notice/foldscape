import MetalKit
import simd

/// The MTKView the renderer draws into, plus the mouse and trackpad controls that move
/// the camera. Input is read here, in AppKit, because SwiftUI's gestures on the Mac don't
/// report right-drags or fine-grained scrolling.
///
/// Controls (drag directions follow "grab the scene and move it"):
/// - drag: orbit, or with the toolbar's Move picker on Light, swing the light the Light tab shows
///   in camera view space (steps 21a, 23b, 56; with a headlight shown, dragging leaves the camera
///   still and displays a HUD notice), or on Fractal, turn the fractal about its middle (step 23c)
/// - Option-drag: swing that light in camera view space, whatever the picker says
/// - right-drag or Shift-drag: pan; on Fractal, Shift-drag slides the fractal instead
/// - on a trackpad: two-finger drag orbits (Shift pans) and pinch zooms without momentum coasting
///   (unless View → Navigation → Trackpad Scroll Zooms is enabled); on a mouse: scroll wheel zooms
///   towards the surface under the pointer with surface-aware front-edge slowing (steps 22a, 56)
/// - Option-scroll: change the field of view
/// - double-click: focus the lens on the surface under the cursor (one undo step)
/// - ⌘-double-click: turn to look at the surface under the cursor and orbit around it (step 22a)
/// - with the gradient ramp's eyedropper on (step 70b-2): the pointer shows on the ramp where the
///   surface under it gets its color, a click adds a stop there or finds the one that is there
///   (Shift-click always adds), Escape switches it off; drags and scrolling move the camera as ever
/// - with the Material Mask's eyedropper on instead (step 70e-2): the pointer shows on the mask's
///   band bar which value its pattern has under it, and a click centers the band there
final class ViewportView: MTKView {
    private let state: AppState

    /// Finds the surface's world point at an image point (`Renderer.probeSurface`).
    /// Handed in by `MetalViewport`, which owns the renderer, so this view never touches it.
    var probeSurface: ((SceneModel, _ x: Double, _ y: Double, _ pixelSize: SIMD2<Int>,
                        @escaping @MainActor (SIMD3<Double>?) -> Void) -> Void)?
    /// Probes both the cursor neighborhood and forward clearance (`Renderer.probeZoom`).
    var probeZoom: ((SceneModel, _ x: Double, _ y: Double, _ pixelSize: SIMD2<Int>,
                     @escaping @MainActor (SurfaceProbeResult) -> Void) -> Void)?
    /// Whether the window can draw this scene's shape now (`Renderer.hasWindowKernels`): false
    /// while the corner says "preparing shader…". Until then nothing is measured: the probe
    /// never compiles a kernel (the app would hang), and the picture still shows the last shape.
    var kernelIsReady: ((SceneModel) -> Bool)?

    /// Degrees of orbit per point of mouse or trackpad two-finger movement.
    static let orbitSpeed = 0.3
    /// Distance change per unit of scroll: trackpads send many small deltas in points,
    /// mouse wheels send a few whole "lines", so each needs its own scale.
    static let preciseScrollSpeed = 0.01
    static let lineScrollSpeed = 0.1

    /// What a scroll-wheel or trackpad two-finger event does (`scrollAction(...)`).
    enum ScrollAction: Equatable {
        case ignore
        case orbit(yawDegrees: Double, pitchDegrees: Double)
        case pan(dx: Double, dy: Double)
        case zoom(factor: Double)
        case zoomFieldOfView(factor: Double)
    }

    /// Maps a scroll event onto trackpad (two-finger Orbit / Shift-Pan, or optional scroll-zoom,
    /// with no momentum coasting) vs. mouse wheel (Zoom with optional inversion). Zero-delta
    /// events (e.g. trackpad `.mayBegin` / `.ended` or horizontal wheel tilts) return `.ignore` so
    /// they never pause playback, wake a resting viewport, or drop an active zoom anchor.
    static func scrollAction(deltaX: Double, deltaY: Double, hasPreciseDeltas: Bool,
                             modifiers: NSEvent.ModifierFlags, momentumPhase: NSEvent.Phase,
                             trackpadScrollZooms: Bool, invertMouseScrollZoom: Bool) -> ScrollAction {
        if hasPreciseDeltas {
            // Drop trackpad momentum coasting so framing stops cleanly when fingers lift.
            guard momentumPhase.isEmpty else { return .ignore }
            if modifiers.contains(.option) {
                guard deltaY != 0 else { return .ignore }
                return .zoomFieldOfView(factor: exp(-deltaY * preciseScrollSpeed))
            }
            if trackpadScrollZooms {
                guard deltaY != 0 else { return .ignore }
                return .zoom(factor: exp(-deltaY * preciseScrollSpeed))
            }
            guard deltaX != 0 || deltaY != 0 else { return .ignore }
            // Match `mouseDragged`'s "grab the scene and move it": +deltaX is fingers moving right,
            // −deltaY is fingers moving up (AppKit's +scrollingDeltaY is downward in natural scroll).
            let dx = deltaX
            let dy = -deltaY
            if modifiers.contains(.shift) {
                return .pan(dx: dx, dy: dy)
            }
            return .orbit(yawDegrees: -dx * orbitSpeed, pitchDegrees: -dy * orbitSpeed)
        }
        guard deltaY != 0 else { return .ignore }
        let signedY = invertMouseScrollZoom ? -deltaY : deltaY
        let factor = exp(-signedY * lineScrollSpeed)
        return modifiers.contains(.option) ? .zoomFieldOfView(factor: factor) : .zoom(factor: factor)
    }

    init(state: AppState) {
        self.state = state
        super.init(frame: .zero, device: nil)
    }

    required init(coder: NSCoder) { fatalError("ViewportView is not loaded from a storyboard") }

    // Take the keyboard when the window opens, so menu keys and typing aren't caught by the
    // first text box in the inspector (SwiftUI would otherwise focus it).
    override var acceptsFirstResponder: Bool { true }
    nonisolated(unsafe) private var screenObservers: [NSObjectProtocol] = []

    deinit {
        for observer in screenObservers { NotificationCenter.default.removeObserver(observer) }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        for observer in screenObservers { center.removeObserver(observer) }
        screenObservers = []
        window?.makeFirstResponder(self)
        isPaused = false
        guard let window else { return }
        // Wake a converged, paused view if the display or its HDR headroom changes.
        let wake: @Sendable (Notification) -> Void = { [weak self] _ in
            Task { @MainActor in self?.isPaused = false }
        }
        screenObservers = [
            center.addObserver(forName: NSWindow.didChangeScreenNotification, object: window, queue: .main, using: wake),
            center.addObserver(forName: NSWindow.didChangeScreenProfileNotification, object: window, queue: .main, using: wake),
            center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main, using: wake),
        ]
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        isPaused = false
        updateReticleScale()
    }

    override func layout() {
        super.layout()
        updateReticlePosition()
        drawLightGuide()
    }

    // MARK: Orbit pivot reticle (step 56)

    /// Lightweight `CALayer` crosshair shown briefly at the viewport center (where `camera.target`
    /// always projects) whenever the orbit pivot moves. Lives in Core Animation so drags and
    /// scrolls trigger zero SwiftUI observation or layout.
    private var pivotReticleLayer: CALayer?
    private var pivotFadeTask: Task<Void, Never>?

    func flashPivotReticle() {
        let reticle = ensurePivotReticleLayer()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        reticle.removeAnimation(forKey: "fadeOut")
        reticle.position = CGPoint(x: bounds.midX, y: bounds.midY)
        reticle.opacity = 0.85
        CATransaction.commit()

        pivotFadeTask?.cancel()
        pivotFadeTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled, let self, let layer = self.pivotReticleLayer else { return }
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = layer.presentation()?.opacity ?? layer.opacity
            fade.toValue = Float(0)
            fade.duration = 0.35
            fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.opacity = 0
            CATransaction.commit()
            layer.add(fade, forKey: "fadeOut")
        }
    }

    private func ensurePivotReticleLayer() -> CALayer {
        if let existing = pivotReticleLayer { return existing }
        wantsLayer = true
        let container = CALayer()
        container.bounds = CGRect(x: -16, y: -16, width: 32, height: 32)
        container.position = CGPoint(x: bounds.midX, y: bounds.midY)
        container.opacity = 0
        container.zPosition = 10

        let path = CGMutablePath()
        let ringRadius: CGFloat = 6.5
        path.addEllipse(in: CGRect(x: -ringRadius, y: -ringRadius, width: ringRadius * 2, height: ringRadius * 2))
        let inner: CGFloat = 9.5, outer: CGFloat = 14.5
        path.move(to: CGPoint(x: -outer, y: 0)); path.addLine(to: CGPoint(x: -inner, y: 0))
        path.move(to: CGPoint(x: inner, y: 0)); path.addLine(to: CGPoint(x: outer, y: 0))
        path.move(to: CGPoint(x: 0, y: -outer)); path.addLine(to: CGPoint(x: 0, y: -inner))
        path.move(to: CGPoint(x: 0, y: inner)); path.addLine(to: CGPoint(x: 0, y: outer))
        path.addEllipse(in: CGRect(x: -1, y: -1, width: 2, height: 2))

        let halo = CAShapeLayer()
        halo.path = path
        halo.fillColor = nil
        halo.strokeColor = NSColor.black.withAlphaComponent(0.55).cgColor
        halo.lineWidth = 2.6
        halo.lineCap = .round

        let stroke = CAShapeLayer()
        stroke.path = path
        stroke.fillColor = nil
        stroke.strokeColor = NSColor.white.withAlphaComponent(0.9).cgColor
        stroke.lineWidth = 1.1
        stroke.lineCap = .round

        container.addSublayer(halo)
        container.addSublayer(stroke)
        layer?.addSublayer(container)
        pivotReticleLayer = container
        updateReticleScale()
        return container
    }

    private func updateReticlePosition() {
        guard let reticle = pivotReticleLayer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        reticle.position = CGPoint(x: bounds.midX, y: bounds.midY)
        CATransaction.commit()
    }

    private func updateReticleScale() {
        let scale = window?.backingScaleFactor ?? 2
        pivotReticleLayer?.contentsScale = scale
        pivotReticleLayer?.sublayers?.forEach { $0.contentsScale = scale }
        lightGuideLayer?.contentsScale = scale
        lightGuideLayer?.sublayers?.forEach { $0.contentsScale = scale }
    }

    // MARK: The Light Guide (step 83)

    /// The shown Local light's outline over the picture (`LightGuide`): its bulb, the line to
    /// its aim, a cross on the aim and a narrowed beam's rim. Layers, like the pivot reticle,
    /// and handed a new guide as each frame starts (`MetalViewport`), so an orbit or a light
    /// drag moves it with nothing for SwiftUI to watch.
    private var lightGuideLayer: CALayer?
    private var lightGuide: LightGuide?
    /// What the layers were last drawn from, so a frame that changes nothing costs a comparison.
    private var drawnLightGuide: (guide: LightGuide, size: CGSize)?

    /// The arms of the cross on the aim, from `crossGap` to `crossArm` points out, and the
    /// dot at the bulb's middle: sizes on screen, whatever the zoom.
    private static let crossGap: CGFloat = 3
    private static let crossArm: CGFloat = 9
    private static let bulbDot: CGFloat = 2

    func showLightGuide(_ guide: LightGuide?) {
        lightGuide = guide.flatMap { $0.isEmpty ? nil : $0 }
        drawLightGuide()
    }

    private func drawLightGuide() {
        guard let guide = lightGuide, bounds.width > 0, bounds.height > 0 else {
            if drawnLightGuide != nil {
                drawnLightGuide = nil
                withoutAnimation { lightGuideLayer?.isHidden = true }
            }
            return
        }
        if let drawn = drawnLightGuide, drawn.guide == guide, drawn.size == bounds.size { return }
        drawnLightGuide = (guide, bounds.size)

        // The guide counts 0…1 across and down the picture; the view's points count up.
        let size = bounds.size
        func point(_ at: SIMD2<Double>) -> CGPoint {
            CGPoint(x: at.x * size.width, y: (1 - at.y) * size.height)
        }
        func add(_ runs: [LightGuide.Run], to path: CGMutablePath) {
            for run in runs { path.addLines(between: run.map(point)) }
        }
        let solid = CGMutablePath()
        add(guide.bulbOutline, to: solid)
        add(guide.aimLine, to: solid)
        if let bulb = guide.bulb.map(point) {
            let dot = Self.bulbDot
            solid.addEllipse(in: CGRect(x: bulb.x - dot, y: bulb.y - dot, width: dot * 2, height: dot * 2))
        }
        if let aim = guide.aim.map(point) {
            for (dx, dy) in [(1.0, 0.0), (-1, 0), (0, 1), (0, -1)] as [(CGFloat, CGFloat)] {
                solid.move(to: CGPoint(x: aim.x + dx * Self.crossGap, y: aim.y + dy * Self.crossGap))
                solid.addLine(to: CGPoint(x: aim.x + dx * Self.crossArm, y: aim.y + dy * Self.crossArm))
            }
        }
        let dashed = CGMutablePath()
        add(guide.beamRing, to: dashed)

        let layers = ensureLightGuideLayers()
        withoutAnimation {
            layers.container.frame = bounds
            layers.container.isHidden = false
            for (shape, path) in zip(layers.shapes, [solid, solid, dashed, dashed]) { shape.path = path }
        }
    }

    /// The container and its four shapes: the solid lines and the dashed beam rim, each a dark
    /// line under a light one, as the pivot reticle's, so the guide reads on any picture.
    private func ensureLightGuideLayers() -> (container: CALayer, shapes: [CAShapeLayer]) {
        if let container = lightGuideLayer, let shapes = container.sublayers as? [CAShapeLayer] {
            return (container, shapes)
        }
        wantsLayer = true
        let container = CALayer()
        container.zPosition = 5  // under the pivot reticle
        // A bulb or a beam bigger than the picture ends at the picture's edge.
        container.masksToBounds = true
        let shapes = [false, false, true, true].enumerated().map { index, isDashed in
            let shape = CAShapeLayer()
            let isHalo = index % 2 == 0
            shape.fillColor = nil
            shape.strokeColor = isHalo ? NSColor.black.withAlphaComponent(0.55).cgColor
                : NSColor.white.withAlphaComponent(0.9).cgColor
            shape.lineWidth = isHalo ? 2.6 : 1.1
            shape.lineCap = .round
            shape.lineJoin = .round
            if isDashed { shape.lineDashPattern = [5, 4] }
            container.addSublayer(shape)
            return shape
        }
        layer?.addSublayer(container)
        lightGuideLayer = container
        updateReticleScale()
        return (container, shapes)
    }

    private func withoutAnimation(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    // MARK: The eyedroppers: the gradient ramp's (step 70b-2) and the Material Mask's (step 70e-2)

    /// True while a tool that takes the picture's clicks is on: either eyedropper, the gradient
    /// ramp's or the Material Mask's (step 70e-2), or one of a light's tools (step 82). Mirrors
    /// `ViewportState` (`MetalViewport.updateNSView`), for the cursor.
    var eyedropperIsOn = false {
        didSet {
            guard eyedropperIsOn != oldValue else { return }
            window?.invalidateCursorRects(for: self)
            eyedropperPress = nil
            eyedropperLitAStop = false
        }
    }
    /// Where the button went down with the eyedropper on, until the pointer moves far enough
    /// to make it a drag: a press and release in one place is the eyedropper's click.
    private var eyedropperPress: CGPoint?
    /// True after a click lit up a stop, until the pointer next moves.
    private var eyedropperLitAStop = false
    private static let eyedropperClickSlop = 3.0

    override func resetCursorRects() {
        super.resetCursorRects()
        if eyedropperIsOn { addCursorRect(bounds, cursor: .crosshair) }
    }

    // Mouse-moved events only arrive through a tracking area.
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                       owner: self))
    }

    override func mouseMoved(with event: NSEvent) {
        // A light's tool shows nothing under the pointer: only the eyedroppers read as it moves.
        guard eyedropperIsOn, state.viewport.lightClickTool == nil else { return }
        if eyedropperLitAStop {
            eyedropperLitAStop = false
            state.viewport.highlightedStop = nil
        }
        let at = imagePoint(point(of: event))
        if state.viewport.maskEyedropperIsOn {
            state.viewport.showProbedMaskValue(state.readMaskValue?(at.x, at.y))
        } else {
            state.viewport.showProbedRampPosition(state.rampPosition(atImageX: at.x, y: at.y))
        }
    }

    override func mouseExited(with event: NSEvent) {
        guard eyedropperIsOn else { return }
        if eyedropperLitAStop {
            eyedropperLitAStop = false
            state.viewport.highlightedStop = nil
        }
        state.viewport.showProbedRampPosition(nil)
        state.viewport.showProbedMaskValue(nil)
    }

    override func keyDown(with event: NSEvent) {
        if eyedropperIsOn, event.keyCode == 53 {  // Escape
            state.viewport.eyedropperIsOn = false
            state.viewport.maskEyedropperIsOn = false
            state.viewport.lightClickTool = nil
        } else {
            super.keyDown(with: event)
        }
    }

    /// A view point (origin bottom-left) as an image point: 0…1 across and down.
    private func imagePoint(_ point: CGPoint) -> (x: Double, y: Double) {
        (point.x / max(bounds.width, 1), 1 - point.y / max(bounds.height, 1))
    }

    // Let the first click in an inactive window start a drag straight away.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Where the cursor was at the last mouse event, in view points (origin bottom-left).
    /// Movement is measured from cursor positions rather than the event's deltaX/deltaY,
    /// because synthesized events (screen recorders, remote control, test tools) often
    /// leave those deltas at zero.
    private var lastDragPoint: CGPoint?

    /// True from the second press of a double-click until the button comes up: that press
    /// focuses and never orbits, even if the mouse moves a little before it's released.
    /// (The first press can't be told apart from the start of a drag, but a double-click
    /// doesn't move, so it doesn't orbit either.)
    private var isFocusClick = false

    /// Set at the press when the drag swings a light: which one, and whether it was behind the
    /// scene then, kept for the whole drag (`Light.swing`). Nil when the drag moves the camera.
    private var lightDrag: (light: LightChoice, fromBehind: Bool)?
    /// True when the user started a Light drag while a Headlight is picked: suppresses silently
    /// orbiting the camera and displays a clear HUD notice on drag instead.
    private var blockedLightDrag = false
    /// Avoids re-posting the blocked-Headlight notice on every mouse-drag tick.
    private var warnedBlockedLightDrag = false
    /// Set at the press when the drag moves the fractal (Move: Fractal, no Option): a drag turns
    /// it, Shift-drag slides it.
    private var movesFractal = false
    /// `AppState.pictureDragDiscards` at the press: once it differs, an undo has dropped this drag.
    private var discardsAtPress = 0

    override func mouseDown(with event: NSEvent) {
        pendingZoom = nil
        pendingCommit = .none
        zoomProbeGeneration &+= 1
        // With the eyedropper on, every press may be its click, the second of a double-click
        // too: focusing the lens there would be a second, unasked edit.
        eyedropperPress = eyedropperIsOn ? point(of: event) : nil
        if event.clickCount == 2, !eyedropperIsOn {
            isFocusClick = true
            if event.modifierFlags.contains(.command) {
                orbitAround(point(of: event))
            } else {
                focus(at: point(of: event))
            }
        } else {
            isFocusClick = false  // in case the last focus click's mouseUp never arrived
            blockedLightDrag = false
            warnedBlockedLightDrag = false
            lastDragPoint = point(of: event)
            let flags = event.modifierFlags
            let swingsLight = flags.contains(.option) || (state.viewport.moveTarget == .light && !flags.contains(.shift))
            if swingsLight {
                if let light = state.draggableLight {
                    lightDrag = (light, state.isBehindScene(light))
                } else {
                    lightDrag = nil
                    blockedLightDrag = true
                }
            } else {
                lightDrag = nil
            }
            movesFractal = state.viewport.moveTarget == .fractal && !flags.contains(.option)
            discardsAtPress = state.pictureDragDiscards
        }
    }
    override func rightMouseDown(with event: NSEvent) { lastDragPoint = point(of: event) }
    override func mouseUp(with event: NSEvent) {
        if let press = eyedropperPress {
            eyedropperPress = nil
            let at = imagePoint(press)
            let forcingNew = event.modifierFlags.contains(.shift)
            // A light's tool measures the surface on the GPU: not while its kernel still compiles.
            let lightTool = state.viewport.lightClickTool
            let canProbe = lightTool == nil || shapeCanBeProbed()
            FileMenu.afterEditing { [state] in
                if let lightTool {
                    if canProbe { Task { await state.clickLight(lightTool, atImageX: at.x, y: at.y) } }
                    return
                }
                if state.viewport.maskEyedropperIsOn {
                    state.centerMaskBand(atImageX: at.x, y: at.y)
                    return
                }
                let pick = state.pickGradientStop(atImageX: at.x, y: at.y, forcingNew: forcingNew)
                if case .nothing = pick {} else if case .full = pick {} else { self.eyedropperLitAStop = true }
            }
        }
        lastDragPoint = nil
        isFocusClick = false
        lightDrag = nil
        blockedLightDrag = false
        warnedBlockedLightDrag = false
        movesFractal = false
        state.commitMoves()
    }
    override func rightMouseUp(with event: NSEvent) {
        lastDragPoint = nil
        state.commitMovingCamera()
    }

    override func mouseDragged(with event: NSEvent) {
        guard !isFocusClick else { return }
        if let press = eyedropperPress {
            let now = point(of: event)
            // Still a click: a hand rarely holds the mouse perfectly still while pressing.
            guard hypot(now.x - press.x, now.y - press.y) > Self.eyedropperClickSlop else { return }
            eyedropperPress = nil
            state.viewport.showProbedRampPosition(nil)  // the surface under the pointer is about to move
            state.viewport.showProbedMaskValue(nil)
        }
        if blockedLightDrag {
            if !warnedBlockedLightDrag {
                warnedBlockedLightDrag = true
                state.viewport.showNotice("Headlight moves with the camera — switch to Camera or pick another light")
            }
            return
        }
        if lightDrag != nil || movesFractal, state.pictureDragDiscards != discardsAtPress { return }
        let (dx, dy) = dragDelta(of: event)
        if let lightDrag {
            state.moveLight(lightDrag.light, right: dx * Self.orbitSpeed, up: dy * Self.orbitSpeed,
                            fromBehind: lightDrag.fromBehind)
        } else if movesFractal {
            if event.modifierFlags.contains(.shift) {
                // The shape follows the pointer, so no minus sign as in `pan`.
                let height = max(bounds.height, 1)
                state.slideFractal(rightFraction: dx / height, upFraction: dy / height)
            } else {
                state.turnFractal(right: dx * Self.orbitSpeed, up: dy * Self.orbitSpeed)
            }
        } else if event.modifierFlags.contains(.shift) {
            pan(dx: dx, dy: dy)
        } else {
            // dy is positive when the cursor moves up: dragging the scene up tips its top
            // away from us, which means the camera sinks.
            state.moveCamera { $0.orbit(yawBy: -dx * Self.orbitSpeed, pitchBy: -dy * Self.orbitSpeed) }
        }
    }

    override func rightMouseDragged(with event: NSEvent) {
        let (dx, dy) = dragDelta(of: event)
        pan(dx: dx, dy: dy)
    }

    private func point(of event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }

    /// Cursor movement since the last event, in points, with +y upwards.
    private func dragDelta(of event: NSEvent) -> (dx: Double, dy: Double) {
        let now = point(of: event)
        defer { lastDragPoint = now }
        guard let last = lastDragPoint else { return (0, 0) }
        return (now.x - last.x, now.y - last.y)
    }

    /// Moves the target opposite to the drag, scaled so the scene tracks the cursor.
    private func pan(dx: Double, dy: Double) {
        let height = max(bounds.height, 1)
        state.moveCamera { $0.pan(rightFraction: -dx / height, upFraction: -dy / height) }
    }

    /// Finds the surface under `point` (in view points) in the picture on screen, mixed or not.
    /// The measurement takes about a frame on the GPU; `completion` gets the scene it measured and
    /// the surface point, nil on the sky, with the camera inside the shape, or with no picture.
    /// It is always called: a scroll waits for it (`pendingZoom`).
    private func probe(at point: CGPoint,
                       completion: @escaping @MainActor (SceneModel, SIMD3<Double>?) -> Void) {
        let scene = state.shownScene
        let size = SIMD2(Int(drawableSize.width), Int(drawableSize.height))
        guard size.x > 0, size.y > 0, bounds.width > 0, bounds.height > 0, let probeSurface else {
            completion(scene, nil)
            return
        }
        let at = pictureRead(at: point, in: scene, pixelSize: size)
        probeSurface(scene, at.x, at.y, size) { completion(scene, $0) }
    }

    /// Where the window reads `scene`'s picture under a view point, as an image point (0…1
    /// across and down). The Shaded view is shown bent by Lens distortion while a probe's ray
    /// goes through the unbent picture, so the probes ask here, as a light tool's click does
    /// (`AppState.clickLight`): off the middle the pointer's own place is another part of the
    /// shape (0.09 of the picture away a quarter in from a corner at Lens distortion 0.5).
    private func pictureRead(at point: CGPoint, in scene: SceneModel, pixelSize: SIMD2<Int>) -> SIMD2<Double> {
        let pointed = imagePoint(point)
        return ViewportRenderer.distorted(SIMD2(pointed.x, pointed.y),
                                          aspect: Double(pixelSize.x) / Double(pixelSize.y), amount: shownBend(of: scene))
    }

    /// How far the window shows `scene`'s picture bent: its Lens distortion in the Shaded view,
    /// none in a debug view (the present pass bends only the Shaded picture).
    private func shownBend(of scene: SceneModel) -> Double {
        state.viewport.debugView == .shaded ? scene.post.lensDistortion : 0
    }

    /// Probes both the cursor's neighborhood and forward clearance (`Renderer.probeZoom`).
    private func probeForZoom(at point: CGPoint,
                              completion: @escaping @MainActor (SceneModel, SurfaceProbeResult) -> Void) {
        let scene = state.shownScene
        let size = SIMD2(Int(drawableSize.width), Int(drawableSize.height))
        guard size.x > 0, size.y > 0, bounds.width > 0, bounds.height > 0, kernelIsReady?(scene) != false else {
            completion(scene, SurfaceProbeResult())
            return
        }
        let at = pictureRead(at: point, in: scene, pixelSize: size)
        if let probeZoom {
            probeZoom(scene, at.x, at.y, size) { completion(scene, $0) }
        } else if let probeSurface {
            probeSurface(scene, at.x, at.y, size) { completion(scene, SurfaceProbeResult(surface: $0, nearestAhead: nil)) }
        } else {
            completion(scene, SurfaceProbeResult())
        }
    }

    /// False, with a notice, while the shape's kernel is still compiling ("preparing shader…"):
    /// a double-click then has no picture of the shape to point at, and the probe's empty answer
    /// would read as "No surface under pointer". A scroll needs no notice: it zooms plainly.
    private func shapeCanBeProbed() -> Bool {
        guard let kernelIsReady, !kernelIsReady(state.shownScene) else { return true }
        state.viewport.showNotice("Shader still preparing")
        return false
    }

    /// Sets the lens's focus to the surface under `point`: a multiple of the camera's distance at
    /// the click, measured along its forward axis (the focus plane faces the camera). A dolly while
    /// the probe runs would shift the plane slightly; too short to matter. Sky or inside: brief notice.
    private func focus(at point: CGPoint) {
        guard shapeCanBeProbed() else { return }
        state.pause()  // an edit; and a probe's answer is about one picture (`answerStillHolds`)
        probe(at: point) { [state] scene, surface in
            guard Self.answerStillHolds(for: scene, in: state) else { return }
            guard let surface else {
                state.viewport.showNotice("No surface under pointer to focus")
                return
            }
            let ahead = dot(surface - scene.camera.position, scene.camera.forward)
            state.change(\.lens, actionName: "Focus") {
                $0.setFocusDistance(ahead, cameraDistance: scene.camera.distance)
            }
        }
    }

    /// Turns the camera to the surface under `point` and makes it the orbit target. A camera
    /// move, so not undone (⌘0 resets). Sky or inside: brief notice.
    private func orbitAround(_ point: CGPoint) {
        guard shapeCanBeProbed() else { return }
        pauseForCameraProbe()
        probe(at: point) { [state] scene, surface in
            guard Self.answerStillHolds(for: scene, in: state) else { return }
            guard let surface else {
                state.viewport.showNotice("No surface under pointer to orbit around")
                return
            }
            state.moveCamera { $0.look(at: surface) }
            state.commitMovingCamera()
        }
    }

    // MARK: Scrolling towards the pointer (step 22a)

    /// The surface and forward clearance found for the zoom under way. Stays valid while the
    /// cursor stays put, only this zoom moves the camera, the shape is the one measured, and we
    /// haven't consumed more than half of the measured forward clearance (at which point a
    /// fresh probe refreshes clearance).
    private struct ZoomAnchor {
        var cursor: CGPoint
        var point: SIMD3<Double>?
        var measuredAhead: Double?
        var remainingAhead: Double?
        var camera: OrbitCamera  // the camera after the last zoom; anything else moving it ends the anchor
        /// The shape the surface was found on: another one (a key, the control channel, an
        /// inspector edit with the pointer left over the picture) has its surface elsewhere.
        var fractal: Fractal
        var placement: Placement
        /// How far the picture was shown bent (`shownBend`): bent otherwise, another part of
        /// the shape is under the same pointer.
        var bend: Double

        /// Whether the picture still is the one this was measured on and moved to since, as
        /// `answerStillHolds` asks of a probe's answer: with `cameraOnly` (Custom Camera over a
        /// playing clip, whose shape animates under a camera that stays put) the shape may
        /// differ, or every tick of a scroll would probe again.
        func stillHolds(for shown: SceneModel, bend shownBend: Double, cameraOnly: Bool) -> Bool {
            guard camera == shown.camera, bend == shownBend else { return false }
            return cameraOnly || (fractal == shown.fractal && placement == shown.placement)
        }
    }
    private var zoomAnchor: ZoomAnchor?
    /// Zoom factors gathered while the probe is out (about a frame), applied when it answers,
    /// so the first wheel click already heads for the pointer. Nil when no probe is out.
    private var pendingZoom: Double?
    /// How the scroll that is waiting for the probe wants its move written into the scene.
    private var pendingCommit = ZoomCommit.none
    /// Monotonic token invalidated by `mouseDown` and each new zoom probe so a late callback from
    /// an abandoned gesture cannot consume a newer gesture's `pendingZoom`.
    private var zoomProbeGeneration: UInt64 = 0

    /// When a scroll or pinch writes its camera into the scene (`AppState+CameraMove`).
    private enum ZoomCommit: Comparable { case none, afterStill, now }

    /// The cursor may drift this far (points) and keep the surface found for the scroll.
    private let anchorSlack = 3.0

    /// Before a probe whose answer moves the camera: a playing clip stops, as it does for a
    /// drag (`AppState.moveCamera`). Its picture changes every frame, so an answer measured on
    /// one frame was out of date when it came back, and zooming in or a double-click did
    /// nothing. Not with Custom Camera on, whose moves leave the clip playing.
    private func pauseForCameraProbe() {
        if !state.usesCustomCamera { state.pause() }
    }

    /// Whether a probe's answer, measured on `scene`, is still about the picture. With Custom
    /// Camera on over a playing clip the shape may animate under a camera that stays put: the
    /// answer moves only that camera, so only it has to be unchanged.
    private static func answerStillHolds(for scene: SceneModel, in state: AppState) -> Bool {
        if state.usesCustomCamera, state.isPlaying { return state.shownScene.camera == scene.camera }
        return state.pictureStillShows(scene)
    }

    /// A scroll or a pinch at `cursor` (view points). Not private: the tests call it, since a
    /// scroll or pinch event with a place in a view can't be made by hand.
    func zoom(by factor: Double, at cursor: CGPoint) {
        pauseForCameraProbe()
        // Zooming out backs away from the orbit target (gently drifting toward the shape's placed
        // middle), so it needs no probe, and the surface found for zooming in is no longer under
        // the cursor: zooming in again looks afresh.
        if factor >= 1, pendingZoom == nil {
            zoomAnchor = nil
            _ = dolly(by: factor, towards: nil, nearestAhead: nil)
            return
        }
        if let pending = pendingZoom {
            pendingZoom = pending * factor
            return
        }
        if var anchor = zoomAnchor,
           anchor.stillHolds(for: state.shownScene, bend: shownBend(of: state.shownScene),
                             cameraOnly: state.usesCustomCamera && state.isPlaying),
           hypot(cursor.x - anchor.cursor.x, cursor.y - anchor.cursor.y) <= anchorSlack {
            let beforePos = anchor.camera.position
            let after = dolly(by: factor, towards: anchor.point, nearestAhead: anchor.remainingAhead)
            anchor.camera = after
            if let remaining = anchor.remainingAhead, let measured = anchor.measuredAhead {
                let updated = remaining - simd_distance(beforePos, after.position)
                if updated < 0.5 * measured {
                    // Refresh clearance on the next tick once we've closed half the gap.
                    zoomAnchor = nil
                    return
                }
                anchor.remainingAhead = updated
            }
            zoomAnchor = anchor
            return
        }
        zoomAnchor = nil
        pendingZoom = factor
        zoomProbeGeneration &+= 1
        let generation = zoomProbeGeneration
        probeForZoom(at: cursor) { [weak self] scene, result in
            guard let self, generation == zoomProbeGeneration, let factor = pendingZoom else { return }
            pendingZoom = nil
            let commit = pendingCommit
            pendingCommit = .none
            guard Self.answerStillHolds(for: scene, in: state) else { return }
            let beforePos = state.shownScene.camera.position
            let after = dolly(by: factor, towards: result.surface, nearestAhead: result.nearestAhead)
            if factor >= 1 {
                // Zoom reversed outward while the probe was in flight: drop the stale surface anchor.
                zoomAnchor = nil
            } else {
                let remaining = result.nearestAhead.map { max(0, $0 - simd_distance(beforePos, after.position)) }
                let keepAnchor: Bool
                if kernelIsReady?(scene) == false {
                    // Nothing was measured ("preparing shader…"): an anchor would pass for open
                    // sky on the next ticks, after the shape has come. Look afresh each tick.
                    keepAnchor = false
                } else if let measured = result.nearestAhead, let remaining, remaining < 0.5 * measured {
                    keepAnchor = false
                } else {
                    keepAnchor = true
                }
                zoomAnchor = keepAnchor
                    ? ZoomAnchor(cursor: cursor, point: result.surface,
                                 measuredAhead: result.nearestAhead, remainingAhead: remaining, camera: after,
                                 fractal: scene.fractal, placement: scene.placement,
                                 bend: self.shownBend(of: scene))
                    : nil
            }
            finishZoom(commit)
        }
    }

    /// Moves the camera towards `point` (scaling zoom-in by `nearestAhead` so a wheel tick near a
    /// front edge slows down smoothly instead of punching through), or backs out gently toward the
    /// shape's placed middle; returns the resulting camera.
    private func dolly(by factor: Double, towards point: SIMD3<Double>?, nearestAhead: Double?) -> OrbitCamera {
        let shapeMiddle = state.shownScene.placement.position
        state.moveCamera { camera in
            if factor >= 1 {
                camera.dollyOut(by: factor, recenteringToward: shapeMiddle)
            } else {
                let effective = camera.surfaceAwareDollyFactor(factor, towards: point, nearestAhead: nearestAhead)
                if let point {
                    camera.dolly(by: effective, towards: point)
                } else {
                    camera.dolly(by: effective)
                }
            }
        }
        return state.shownScene.camera
    }

    /// Writes the zoom into the scene as asked, or once the probe has answered and moved the camera
    /// (a move after a commit would be left unwritten).
    private func finishZoom(_ commit: ZoomCommit) {
        if pendingZoom != nil {
            pendingCommit = max(pendingCommit, commit)
            return
        }
        switch commit {
        case .none: break
        case .afterStill: state.commitMovingCamera(afterStillFor: Self.wheelStillTime)
        case .now: state.commitMovingCamera()
        }
    }

    override func scrollWheel(with event: NSEvent) {
        let action = Self.scrollAction(
            deltaX: event.scrollingDeltaX,
            deltaY: event.scrollingDeltaY,
            hasPreciseDeltas: event.hasPreciseScrollingDeltas,
            modifiers: event.modifierFlags,
            momentumPhase: event.momentumPhase,
            trackpadScrollZooms: state.viewport.trackpadScrollZooms,
            invertMouseScrollZoom: state.viewport.invertMouseScrollZoom
        )
        switch action {
        case .ignore:
            break
        case let .orbit(yawDegrees, pitchDegrees):
            state.moveCamera { $0.orbit(yawBy: yawDegrees, pitchBy: pitchDegrees) }
        case let .pan(dx, dy):
            pan(dx: dx, dy: dy)
        case let .zoom(factor):
            zoom(by: factor, at: point(of: event))
        case let .zoomFieldOfView(factor):
            state.moveCamera { $0.zoomFieldOfView(by: factor) }
        }
        if event.phase.isEmpty && event.momentumPhase.isEmpty {
            if action != .ignore { finishZoom(.afterStill) }  // a mouse wheel
        } else if Self.endsGesture(phase: event.phase, momentumPhase: event.momentumPhase) {
            finishZoom(.now)
        }
    }

    /// How long a mouse wheel stays still before its move counts as finished.
    static let wheelStillTime = Duration.milliseconds(250)

    override func magnify(with event: NSEvent) {
        // Pinching outwards (positive magnification) moves closer.
        zoom(by: exp(-event.magnification), at: point(of: event))
        if Self.endsGesture(phase: event.phase, momentumPhase: []) { finishZoom(.now) }
    }

    /// Whether this scroll or pinch event ends the move, so the camera is written into the scene.
    /// A trackpad scroll ends when the fingers lift (phase ended), then again when its coasting
    /// stops (momentum phase ended). A mouse wheel has no phases: it ends on a timer (`scrollWheel`).
    static func endsGesture(phase: NSEvent.Phase, momentumPhase: NSEvent.Phase) -> Bool {
        let over: NSEvent.Phase = [.ended, .cancelled]
        return !phase.intersection(over).isEmpty || !momentumPhase.intersection(over).isEmpty
    }
}
