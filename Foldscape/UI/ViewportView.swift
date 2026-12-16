import MetalKit

/// The MTKView the renderer draws into, plus the mouse and trackpad controls that move
/// the camera. Input is read here, in AppKit, because SwiftUI's gestures on the Mac don't
/// report right-drags or fine-grained scrolling.
///
/// Controls (drag directions follow "grab the scene and move it"):
/// - drag: orbit, or with the toolbar's Move picker on Light, swing the light the Light tab shows
///   (steps 21a, 23b; a headlight travels with the camera, so then the camera orbits), or on Fractal,
///   turn the fractal about its middle (step 23c)
/// - Option-drag: swing that light, whatever the picker says
/// - right-drag or Shift-drag: pan; on Fractal, Shift-drag slides the fractal instead
/// - scroll, or pinch on a trackpad: move closer / further, towards the surface under the pointer
///   (step 22a; over the sky, towards the orbit target)
/// - Option-scroll: change the field of view
/// - double-click: focus the lens on the surface under the cursor (one undo step)
/// - ⌘-double-click: turn to look at the surface under the cursor and orbit around it (step 22a)
final class ViewportView: MTKView {
    private let state: AppState

    /// Finds the surface's world point at an image point (`Renderer.probeSurface`).
    /// Handed in by `MetalViewport`, which owns the renderer, so this view never touches it.
    var probeSurface: ((SceneModel, _ x: Double, _ y: Double, _ pixelSize: SIMD2<Int>,
                        @escaping @MainActor (SIMD3<Double>?) -> Void) -> Void)?

    /// Degrees of orbit per point of mouse movement.
    private let orbitSpeed = 0.3
    /// Distance change per unit of scroll: trackpads send many small deltas in points,
    /// mouse wheels send a few whole "lines", so each needs its own scale.
    private let preciseScrollSpeed = 0.01
    private let lineScrollSpeed = 0.1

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
    /// Set at the press when the drag moves the fractal (Move: Fractal, no Option): a drag turns
    /// it, Shift-drag slides it.
    private var movesFractal = false

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            isFocusClick = true
            if event.modifierFlags.contains(.command) {
                orbitAround(point(of: event))
            } else {
                focus(at: point(of: event))
            }
        } else {
            isFocusClick = false  // in case the last focus click's mouseUp never arrived
            lastDragPoint = point(of: event)
            let flags = event.modifierFlags
            let swingsLight = flags.contains(.option) || (state.moveTarget == .light && !flags.contains(.shift))
            if swingsLight, let light = state.draggableLight {
                lightDrag = (light, state.isBehindScene(light))
            } else {
                lightDrag = nil
            }
            movesFractal = state.moveTarget == .fractal && !flags.contains(.option)
        }
    }
    override func rightMouseDown(with event: NSEvent) { lastDragPoint = point(of: event) }
    override func mouseUp(with event: NSEvent) {
        lastDragPoint = nil
        isFocusClick = false
        lightDrag = nil
        movesFractal = false
        state.commitMovingCamera()
        state.commitMovingLight()
        state.commitMovingPlacement()
    }
    override func rightMouseUp(with event: NSEvent) {
        lastDragPoint = nil
        state.commitMovingCamera()
    }

    override func mouseDragged(with event: NSEvent) {
        guard !isFocusClick else { return }
        let (dx, dy) = dragDelta(of: event)
        if let lightDrag {
            state.moveLight(lightDrag.light, right: dx * orbitSpeed, up: dy * orbitSpeed,
                            fromBehind: lightDrag.fromBehind)
        } else if movesFractal {
            if event.modifierFlags.contains(.shift) {
                // The shape follows the pointer, so no minus sign as in `pan`.
                let height = max(bounds.height, 1)
                state.slideFractal(rightFraction: dx / height, upFraction: dy / height)
            } else {
                state.turnFractal(right: dx * orbitSpeed, up: dy * orbitSpeed)
            }
        } else if event.modifierFlags.contains(.shift) {
            pan(dx: dx, dy: dy)
        } else {
            // dy is positive when the cursor moves up: dragging the scene up tips its top
            // away from us, which means the camera sinks.
            state.moveCamera { $0.orbit(yawBy: -dx * orbitSpeed, pitchBy: -dy * orbitSpeed) }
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
        let x = point.x / bounds.width
        let y = 1 - point.y / bounds.height  // view points count up from the bottom; the image counts down
        probeSurface(scene, x, y, size) { completion(scene, $0) }
    }

    /// Sets the lens's focus to the surface under `point`: a multiple of the camera's distance at
    /// the click, measured along its forward axis (the focus plane faces the camera). A dolly while
    /// the probe runs would shift the plane slightly; too short to matter. Sky or inside: nothing.
    private func focus(at point: CGPoint) {
        probe(at: point) { [state] scene, surface in
            guard let surface else { return }
            let ahead = dot(surface - scene.camera.position, scene.camera.forward)
            var lens = state.scene.lens
            lens.setFocusDistance(ahead, cameraDistance: scene.camera.distance)
            state.set(\.lens, to: lens, actionName: "Focus")
        }
    }

    /// Turns the camera to the surface under `point` and makes it the orbit target. A camera
    /// move, so not undone (⌘0 resets). Sky or inside: nothing.
    private func orbitAround(_ point: CGPoint) {
        probe(at: point) { [state] _, surface in
            guard let surface else { return }
            state.moveCamera { $0.look(at: surface) }
            state.commitMovingCamera()
        }
    }

    // MARK: Scrolling towards the pointer (step 22a)

    /// The surface found under the cursor for the scroll under way. It stays right while the
    /// cursor stays put and only this scroll moves the camera: the camera slides along the ray to
    /// the point, so the point stays under the cursor. `point` is nil over the sky (or inside).
    private struct ZoomAnchor {
        var cursor: CGPoint
        var point: SIMD3<Double>?
        var camera: OrbitCamera  // the camera after the last zoom; anything else moving it ends the anchor
    }
    private var zoomAnchor: ZoomAnchor?
    /// Zoom factors gathered while the probe is out (about a frame), applied when it answers,
    /// so the first wheel click already heads for the pointer. Nil when no probe is out.
    private var pendingZoom: Double?
    /// How the scroll that is waiting for the probe wants its move written into the scene.
    private var pendingCommit = ZoomCommit.none

    /// When a scroll or pinch writes its camera into the scene (`AppState+CameraMove`).
    private enum ZoomCommit: Comparable { case none, afterStill, now }

    /// The cursor may drift this far (points) and keep the surface found for the scroll.
    private let anchorSlack = 3.0

    private func zoom(by factor: Double, at cursor: CGPoint) {
        // Zooming out backs straight away from the orbit centre (`OrbitCamera.dolly(by:towards:)`),
        // so it needs no probe, and the surface found for zooming in is no longer under the cursor:
        // zooming in again must look afresh (it used to head for that stale point).
        if factor >= 1, pendingZoom == nil {
            zoomAnchor = nil
            _ = dolly(by: factor, towards: nil)
            return
        }
        if let pending = pendingZoom {
            pendingZoom = pending * factor
            return
        }
        if var anchor = zoomAnchor, anchor.camera == state.scene.camera,
           hypot(cursor.x - anchor.cursor.x, cursor.y - anchor.cursor.y) <= anchorSlack {
            anchor.camera = dolly(by: factor, towards: anchor.point)
            zoomAnchor = anchor
            return
        }
        zoomAnchor = nil
        pendingZoom = factor
        probe(at: cursor) { [weak self] _, surface in
            guard let self, let factor = pendingZoom else { return }
            pendingZoom = nil
            zoomAnchor = ZoomAnchor(cursor: cursor, point: surface, camera: dolly(by: factor, towards: surface))
            let commit = pendingCommit
            pendingCommit = .none
            finishZoom(commit)
        }
    }

    /// Moves the camera towards `point`, or towards its target when there is none; returns the result.
    private func dolly(by factor: Double, towards point: SIMD3<Double>?) -> OrbitCamera {
        state.moveCamera { camera in
            if let point { camera.dolly(by: factor, towards: point) } else { camera.dolly(by: factor) }
        }
        return state.scene.camera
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
        let speed = event.hasPreciseScrollingDeltas ? preciseScrollSpeed : lineScrollSpeed
        // exp turns an additive scroll amount into a multiplicative factor, so every tick feels
        // the same near or far, and in and back out by the same amount gives the same distance.
        let factor = exp(-event.scrollingDeltaY * speed)
        if event.modifierFlags.contains(.option) {
            state.moveCamera { $0.zoomFieldOfView(by: factor) }
        } else {
            zoom(by: factor, at: point(of: event))
        }
        if event.phase.isEmpty && event.momentumPhase.isEmpty {
            finishZoom(.afterStill)  // a mouse wheel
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
