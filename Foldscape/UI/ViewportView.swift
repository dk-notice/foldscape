import MetalKit

/// The MTKView the renderer draws into, plus the mouse and trackpad controls that move
/// the camera. Input is read here, in AppKit, because SwiftUI's gestures on the Mac don't
/// report right-drags or fine-grained scrolling.
///
/// Controls (drag directions follow "grab the scene and move it"):
/// - drag: orbit
/// - right-drag or Shift-drag: pan
/// - scroll, or pinch on a trackpad: dolly closer / further
/// - Option-scroll: change the field of view
final class ViewportView: MTKView {
    private let state: AppState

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

    override func mouseDown(with event: NSEvent) { lastDragPoint = point(of: event) }
    override func rightMouseDown(with event: NSEvent) { lastDragPoint = point(of: event) }
    override func mouseUp(with event: NSEvent) { lastDragPoint = nil }
    override func rightMouseUp(with event: NSEvent) { lastDragPoint = nil }

    override func mouseDragged(with event: NSEvent) {
        let (dx, dy) = dragDelta(of: event)
        if event.modifierFlags.contains(.shift) {
            pan(dx: dx, dy: dy)
        } else {
            // dy is positive when the cursor moves up: dragging the scene up tips its top
            // away from us, which means the camera sinks.
            state.scene.camera.orbit(yawBy: -dx * orbitSpeed, pitchBy: -dy * orbitSpeed)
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
        state.scene.camera.pan(rightFraction: -dx / height, upFraction: -dy / height)
    }

    override func scrollWheel(with event: NSEvent) {
        let speed = event.hasPreciseScrollingDeltas ? preciseScrollSpeed : lineScrollSpeed
        // exp turns an additive scroll amount into a multiplicative factor, so scrolling
        // in and back out by the same amount returns exactly to the start.
        let factor = exp(-event.scrollingDeltaY * speed)
        if event.modifierFlags.contains(.option) {
            state.scene.camera.zoomFieldOfView(by: factor)
        } else {
            state.scene.camera.dolly(by: factor)
        }
    }

    override func magnify(with event: NSEvent) {
        // Pinching outwards (positive magnification) moves closer.
        state.scene.camera.dolly(by: exp(-event.magnification))
    }
}
