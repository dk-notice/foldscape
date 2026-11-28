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

    // Let the first click in an inactive window start a drag straight away.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDragged(with event: NSEvent) {
        if event.modifierFlags.contains(.shift) {
            pan(with: event)
        } else {
            // deltaY is positive when the mouse moves down: dragging the scene down tips
            // its top towards us, which means the camera rises.
            state.camera.orbit(yawBy: -event.deltaX * orbitSpeed, pitchBy: event.deltaY * orbitSpeed)
        }
    }

    override func rightMouseDragged(with event: NSEvent) { pan(with: event) }

    /// Moves the target opposite to the drag, scaled so the scene tracks the cursor.
    private func pan(with event: NSEvent) {
        let height = max(bounds.height, 1)
        state.camera.pan(rightFraction: -event.deltaX / height, upFraction: event.deltaY / height)
    }

    override func scrollWheel(with event: NSEvent) {
        let speed = event.hasPreciseScrollingDeltas ? preciseScrollSpeed : lineScrollSpeed
        // exp turns an additive scroll amount into a multiplicative factor, so scrolling
        // in and back out by the same amount returns exactly to the start.
        let factor = exp(-event.scrollingDeltaY * speed)
        if event.modifierFlags.contains(.option) {
            state.camera.zoomFieldOfView(by: factor)
        } else {
            state.camera.dolly(by: factor)
        }
    }

    override func magnify(with event: NSEvent) {
        // Pinching outwards (positive magnification) moves closer.
        state.camera.dolly(by: exp(-event.magnification))
    }
}
