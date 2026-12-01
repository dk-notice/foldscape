import AppKit

/// A view whose layers follow the screen's refresh while `isRunning`, outside SwiftUI: changing
/// a layer never makes SwiftUI lay out the window. Step 18b: during playback the timeline's
/// cursor and time were SwiftUI `TimelineView`s, and their redraw every frame re-laid out the
/// whole window (60 % of the main thread's work). The same rule as the moving camera
/// (`AppState+CameraMove`): nothing SwiftUI watches changes at frame rate.
final class ClockLayerView: NSView {
    /// Updates the layers for now: every frame while running, and when called by its owner.
    var onFrame: (ClockLayerView) -> Void = { _ in }
    var isRunning = false {
        didSet { link?.isPaused = !isRunning }
    }
    private var link: CADisplayLink?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError("Not used from a nib") }

    override var isFlipped: Bool { true }
    /// Only draws: clicks and drags reach the views underneath (the ruler's scrub area).
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    // The display link holds on to its target, so it's made only while in a window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        let link = displayLink(target: self, selector: #selector(step))
        link.isPaused = !isRunning
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        onFrame(self)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        onFrame(self)
    }

    override func layout() {
        super.layout()
        onFrame(self)
    }

    @objc private func step(_ link: CADisplayLink) { onFrame(self) }

    /// Adds a layer this view moves every frame. Its implicit animations are turned off (a
    /// quarter-second slide per change would trail the clock), on the layer itself rather than
    /// with `CATransaction.setDisableActions`, which would also reach SwiftUI's own changes in
    /// the same transaction.
    func addMovingLayer(_ layer: CALayer) {
        let still = NSNull()
        layer.actions = ["position": still, "bounds": still, "frame": still, "path": still, "contents": still,
                         "string": still, "foregroundColor": still, "strokeColor": still]
        self.layer?.addSublayer(layer)
    }

    /// Runs `change` with dynamic colors resolved for this view's light or dark appearance. The
    /// changes go out with the run loop's own transaction: a `CATransaction.begin()`/`commit()`
    /// pair here would send each frame's change to the screen on its own, measured at a quarter
    /// of the main thread's playback work.
    func updateLayers(_ change: () -> Void) {
        effectiveAppearance.performAsCurrentDrawingAppearance(change)
    }
}
