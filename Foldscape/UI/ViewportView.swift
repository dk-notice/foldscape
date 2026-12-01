import MetalKit

/// The MTKView the renderer draws into, plus the mouse and trackpad controls that move
/// the camera. Input is read here, in AppKit, because SwiftUI's gestures on the Mac don't
/// report right-drags or fine-grained scrolling.
///
/// Controls (drag directions follow "grab the scene and move it"):
/// - drag: orbit, or with the toolbar's Move picker on Sun, swing the sun (step 21a)
/// - Option-drag: swing the sun, whatever the picker says
/// - right-drag or Shift-drag: pan
/// - scroll, or pinch on a trackpad: dolly closer / further
/// - Option-scroll: change the field of view
/// - double-click: focus the lens on the surface under the cursor (one undo step)
final class ViewportView: MTKView {
    private let state: AppState

    /// Measures how far ahead the surface is at an image point (`Renderer.measureFocusDistance`).
    /// Handed in by `MetalViewport`, which owns the renderer, so this view never touches it.
    var measureFocusDistance: ((SceneModel, _ x: Double, _ y: Double, _ pixelSize: SIMD2<Int>,
                                @escaping @MainActor (Double?) -> Void) -> Void)?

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
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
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

    /// Set at the press when the drag swings the sun: whether the sun was behind the scene then,
    /// kept for the whole drag (`Lighting.swingSun`). Nil when the drag moves the camera.
    private var sunDragFromBehind: Bool?

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            isFocusClick = true
            focus(at: point(of: event))
        } else {
            isFocusClick = false  // in case the last focus click's mouseUp never arrived
            lastDragPoint = point(of: event)
            let flags = event.modifierFlags
            let swingsSun = flags.contains(.option) || (state.moveTarget == .sun && !flags.contains(.shift))
            sunDragFromBehind = swingsSun ? state.sunIsBehindScene : nil
        }
    }
    override func rightMouseDown(with event: NSEvent) { lastDragPoint = point(of: event) }
    override func mouseUp(with event: NSEvent) {
        lastDragPoint = nil
        isFocusClick = false
        sunDragFromBehind = nil
        state.commitMovingCamera()
        state.commitMovingSun()
    }
    override func rightMouseUp(with event: NSEvent) {
        lastDragPoint = nil
        state.commitMovingCamera()
    }

    override func mouseDragged(with event: NSEvent) {
        guard !isFocusClick else { return }
        let (dx, dy) = dragDelta(of: event)
        if let fromBehind = sunDragFromBehind {
            state.moveSun(right: dx * orbitSpeed, up: dy * orbitSpeed, fromBehind: fromBehind)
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

    /// Sets the lens's focus to the surface under `point`. The measurement takes about a frame on
    /// the GPU; the focus is a multiple of the camera's distance at the click. (A dolly in that
    /// frame would shift the plane slightly; too short to matter.) On the sky, or with the camera
    /// inside the shape, nothing changes.
    private func focus(at point: CGPoint) {
        let scene = state.shownScene  // the shape on screen, mixed or not
        let size = SIMD2(Int(drawableSize.width), Int(drawableSize.height))
        guard size.x > 0, size.y > 0, bounds.width > 0, bounds.height > 0 else { return }
        let x = point.x / bounds.width
        let y = 1 - point.y / bounds.height  // view points count up from the bottom; the image counts down
        measureFocusDistance?(scene, x, y, size) { [state] distance in
            guard let distance else { return }
            var lens = state.scene.lens
            lens.focus = (distance / scene.camera.distance).clamped(to: Lens.focusRange)
            state.set(\.lens, to: lens, actionName: "Focus")
        }
    }

    override func scrollWheel(with event: NSEvent) {
        let speed = event.hasPreciseScrollingDeltas ? preciseScrollSpeed : lineScrollSpeed
        // exp turns an additive scroll amount into a multiplicative factor, so scrolling
        // in and back out by the same amount returns exactly to the start.
        let factor = exp(-event.scrollingDeltaY * speed)
        if event.modifierFlags.contains(.option) {
            state.moveCamera { $0.zoomFieldOfView(by: factor) }
        } else {
            state.moveCamera { $0.dolly(by: factor) }
        }
        if event.phase.isEmpty && event.momentumPhase.isEmpty {
            state.commitMovingCamera(afterStillFor: Self.wheelStillTime)  // a mouse wheel
        } else if Self.endsGesture(phase: event.phase, momentumPhase: event.momentumPhase) {
            state.commitMovingCamera()
        }
    }

    /// How long a mouse wheel stays still before its move counts as finished.
    static let wheelStillTime = Duration.milliseconds(250)

    override func magnify(with event: NSEvent) {
        // Pinching outwards (positive magnification) moves closer.
        state.moveCamera { $0.dolly(by: exp(-event.magnification)) }
        if Self.endsGesture(phase: event.phase, momentumPhase: []) { state.commitMovingCamera() }
    }

    /// Whether this scroll or pinch event ends the move, so the camera is written into the scene.
    /// A trackpad scroll ends when the fingers lift (phase ended), then again when its coasting
    /// stops (momentum phase ended). A mouse wheel has no phases: it ends on a timer (`scrollWheel`).
    static func endsGesture(phase: NSEvent.Phase, momentumPhase: NSEvent.Phase) -> Bool {
        let over: NSEvent.Phase = [.ended, .cancelled]
        return !phase.intersection(over).isEmpty || !momentumPhase.intersection(over).isEmpty
    }
}
