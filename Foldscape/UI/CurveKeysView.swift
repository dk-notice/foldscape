import AppKit
import SwiftUI

/// What the Curve Editor's keys view tells the editor: the pointer's clicks, drags and rests,
/// and what an accessibility client asks of a key. The editor (`TimelineCurveEditor`) does the work.
struct CurveKeyActions {
    /// A press or drag on the graph away from any dot or knob, at `x` in the strip's own points.
    var scrub: (_ x: CGFloat) -> Void = { _ in }
    var scrubEnded: () -> Void = {}
    /// A double-click on the graph away from any dot or knob, in the strip's own points.
    var insert: (CGPoint) -> Void = { _ in }
    /// The pressed key, as it was when pressed, and how far the pointer has gone since
    /// (down is positive, as the graph is drawn).
    var keyDragged: (Timeline.CurveKeyPoint, _ translation: CGSize) -> Void = { _, _ in }
    /// The button came up: the end of a drag, or a click if the key was never dragged.
    var keyReleased: (Timeline.CurveKeyPoint) -> Void = { _ in }
    /// The pressed key went with the button still down (Delete Key, Undo), or the view did.
    var keyDragCancelled: () -> Void = {}
    /// The same three for a handle's knob.
    var handleDragged: (CurveKeys.Handle, _ translation: CGSize) -> Void = { _, _ in }
    var handleReleased: () -> Void = {}
    var handleDragCancelled: () -> Void = {}
    /// The dot or knob the pointer rests on, or nil when it leaves one: what the tooltip is for.
    var hover: (CurveKeysNSView.Hovered?) -> Void = { _ in }
    /// The key's right-click menu, built when it is asked for.
    var menu: (Timeline.CurveKeyPoint) -> NSMenu? = { _ in nil }
    var select: (Timeline.CurveKeyPoint) -> Void = { _ in }
    /// A key's name and value, as accessibility clients read them.
    var label: (Timeline.CurveKeyPoint) -> String = { _ in "" }
    var value: (Timeline.CurveKeyPoint) -> String = { _ in "" }
    /// The cursor's time, as the graph's accessibility value.
    var cursorValue: () -> String = { "" }
}

/// Every key dot and handle knob of the Curve Editor as one view: it draws the ones in view as
/// one picture and takes the pointer for the whole graph, finding what is under it from the
/// keys' places (`CurveKeys`).
///
/// One AppKit view and not a SwiftUI view per key, as on the ruler (`RulerKeysView`): with a
/// view each, every dot's right-click menu was built at every redraw (0.15 s of a cursor move
/// onto a key on a clip of 973 key times), and the views themselves were laid out again.
/// AppKit asks a view for a menu and its accessibility children only when something wants them.
struct CurveKeysView: NSViewRepresentable {
    let keys: CurveKeys
    /// Where in the strip this view's left edge is: it covers the part in view only, since a
    /// zoomed graph can be wider than one layer may be drawn.
    let left: CGFloat
    let actions: CurveKeyActions

    func makeNSView(context: Context) -> CurveKeysNSView { CurveKeysNSView() }

    func updateNSView(_ view: CurveKeysNSView, context: Context) {
        view.actions = actions
        view.left = left
        view.keys = keys
    }

    static func dismantleNSView(_ view: CurveKeysNSView, coordinator: ()) {
        view.cancelPress()
    }
}

final class CurveKeysNSView: NSView {
    /// What the pointer rests on.
    enum Hovered: Equatable {
        case key(UUID)
        case handle(CurveKeys.Side)
    }

    var actions = CurveKeyActions()
    var left: CGFloat = 0 {
        didSet { if left != oldValue { needsDisplay = true } }
    }
    var keys = CurveKeys() {
        didSet {
            guard keys != oldValue else { return }
            needsDisplay = true
            keysChanged(from: oldValue)
        }
    }

    /// What the mouse button went down on, and for a dot or a knob where in the window the
    /// pointer was then: they move under the pointer, so a drag is measured in the window's points.
    private enum Press {
        case graph(clicks: Int)
        case key(Timeline.CurveKeyPoint, start: CGPoint)
        case handle(CurveKeys.Handle, start: CGPoint)
    }
    private var press: Press?
    /// Whether the press before this one was on the graph too: a double-click adds a key
    /// only when both its clicks were, not when the first selected a dot beside it.
    private var lastPressWasOnGraph = false
    private var hovered: Hovered?
    /// The accessibility children, made when first asked for and kept until the keys change.
    private var elements: [NSAccessibilityElement]?

    override var isFlipped: Bool { true }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let accent = NSColor.controlAccentColor
        let background = NSColor.windowBackgroundColor
        let plain = NSColor.labelColor.usingColorSpace(.deviceRGB) ?? .labelColor
        let quiet = NSColor.secondaryLabelColor.usingColorSpace(.deviceRGB) ?? .secondaryLabelColor
        func faded(_ colour: NSColor, _ share: CGFloat) -> CGColor {
            colour.withAlphaComponent(colour.alphaComponent * share).cgColor
        }
        context.translateBy(x: -left, y: 0)
        let from = left + dirtyRect.minX, to = left + dirtyRect.maxX

        // The knobs first: the dots are drawn over them.
        for index in keys.handleIndices(from: from, to: to) {
            let handle = keys.handles[index]
            let isDragged = handle.id == keys.draggedHandle
            let strong = handle.isSelected || isDragged
            let width: CGFloat = strong ? 1.6 : 1.2
            let circle = CurveKeys.frame(around: handle.position, size: CurveKeys.handleSize)
            context.setFillColor(isDragged ? accent.cgColor : background.cgColor)
            context.fillEllipse(in: circle)
            context.setStrokeColor(strong ? accent.cgColor : faded(quiet, 0.75))
            context.setLineWidth(width)
            context.strokeEllipse(in: circle.insetBy(dx: width / 2, dy: width / 2))
        }

        for index in keys.dotIndices(from: from, to: to) {
            let dot = keys.dots[index]
            let isSelected = dot.key.id == keys.selectedID
            // A key without the setting is dimmed.
            context.setAlpha(dot.key.isAbsent ? 0.45 : 1)
            // A ring around a key whose handles were shaped by hand.
            if dot.key.inHandle != nil || dot.key.outHandle != nil {
                context.setStrokeColor(faded(accent, isSelected ? 0.55 : 0.35))
                context.setLineWidth(1.2)
                context.strokeEllipse(in: CurveKeys.frame(around: dot.center, size: CurveKeys.keySize + 5).insetBy(dx: 0.6, dy: 0.6))
            }
            let mark = KeyMark(easing: dot.key.easing).path(in: CurveKeys.frame(around: dot.center, size: CurveKeys.keySize)).cgPath
            context.addPath(mark)
            context.setFillColor(isSelected ? accent.cgColor : faded(plain, 0.85))
            context.fillPath()
            context.addPath(mark)
            context.setStrokeColor(faded(background, 0.85))
            context.setLineWidth(1)
            context.strokePath()
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    // MARK: The pointer

    /// A point of this view in the strip's own points.
    private func stripPoint(_ event: NSEvent) -> CGPoint {
        let point = convert(event.locationInWindow, from: nil)
        return CGPoint(x: point.x + left, y: point.y)
    }

    /// How far the pointer has gone since `start`, down being positive as in the graph.
    private func translation(_ event: NSEvent, from start: CGPoint) -> CGSize {
        CGSize(width: event.locationInWindow.x - start.x, height: start.y - event.locationInWindow.y)
    }

    override func mouseDown(with event: NSEvent) {
        // A press still open had its mouse-up lost (a dialog or another app took the mouse):
        // close it first, or its drag's undo step would stay open under this one.
        cancelOpenDrag(later: false)
        press = nil
        let hit = keys.hit(at: stripPoint(event))
        let isSecondClickOnGraph = lastPressWasOnGraph && event.clickCount == 2
        lastPressWasOnGraph = hit == nil
        switch hit {
        case .dot(let index): press = .key(keys.dots[index].key, start: event.locationInWindow)
        case .handle(let index): press = .handle(keys.handles[index], start: event.locationInWindow)
        case nil:
            press = .graph(clicks: isSecondClickOnGraph ? 2 : 1)
            actions.scrub(stripPoint(event).x)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        switch press {
        case .graph: actions.scrub(stripPoint(event).x)
        case .key(let key, let start): actions.keyDragged(key, translation(event, from: start))
        case .handle(let handle, let start): actions.handleDragged(handle, translation(event, from: start))
        case nil: break
        }
    }

    override func mouseUp(with event: NSEvent) {
        let ended = press
        press = nil
        switch ended {
        case .graph(let clicks):
            actions.scrubEnded()
            if clicks == 2 { actions.insert(stripPoint(event)) }
        case .key(let key, _): actions.keyReleased(key)
        case .handle: actions.handleReleased()
        case nil: break
        }
    }

    /// Tells the editor that a pressed dot's or knob's drag is over without a mouse-up. `later`
    /// when this runs while SwiftUI is updating or removing the view (`updateNSView`,
    /// `dismantleNSView`), when the editor's own state must not be written.
    private func cancelOpenDrag(later: Bool) {
        let actions = actions
        let cancel: (() -> Void)? = switch press {
        case .key: actions.keyDragCancelled
        case .handle: actions.handleDragCancelled
        case .graph, nil: nil
        }
        guard let cancel else { return }
        if later { DispatchQueue.main.async(execute: cancel) } else { cancel() }
    }

    /// Ends a press whose key or view went with the button still down: without it the drag's
    /// undo step would stay open and later edits would record none.
    func cancelPress() {
        cancelOpenDrag(later: true)
        press = nil
        forgetHovered()
    }

    /// What the pointer rested on went while SwiftUI was updating the view: told to the editor
    /// a moment later, as in `cancelPress`.
    private func forgetHovered() {
        guard hovered != nil else { return }
        hovered = nil
        let actions = actions
        DispatchQueue.main.async { actions.hover(nil) }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
        guard let window else { return cancelPress() }
        NotificationCenter.default.addObserver(self, selector: #selector(windowResignedKey),
                                               name: NSWindow.didResignKeyNotification, object: window)
    }

    /// An alert or another app took the keyboard with the button still down: the mouse-up may
    /// go to it and never come here, so the drag ends now, as SwiftUI's gestures ended theirs.
    @objc private func windowResignedKey(_ notification: Notification) {
        cancelPress()
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard case .dot(let index) = keys.hit(at: stripPoint(event)) else { return nil }
        return actions.menu(keys.dots[index].key)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect],
                                       owner: self))
    }

    override func mouseEntered(with event: NSEvent) { setHovered(keys.hit(at: stripPoint(event))) }
    override func mouseMoved(with event: NSEvent) { setHovered(keys.hit(at: stripPoint(event))) }
    override func mouseExited(with event: NSEvent) { setHovered(nil) }

    private func setHovered(_ hit: CurveKeys.Hit?) {
        let new: Hovered? = switch hit {
        case .dot(let index): .key(keys.dots[index].key.id)
        case .handle(let index): .handle(keys.handles[index].side)
        case nil: nil
        }
        guard new != hovered else { return }
        hovered = new
        actions.hover(new)
    }

    /// The dots or knobs changed: what is pressed or hovered may be gone, and the
    /// accessibility children may be out of date.
    private func keysChanged(from old: CurveKeys) {
        switch press {
        case .key(let key, _): if !keys.dots.contains(where: { $0.key.id == key.id }) { cancelPress() }
        case .handle(let handle, _): if !keys.handles.contains(where: { $0.id == handle.id }) { cancelPress() }
        case .graph, nil: break
        }
        if case .key(let id) = hovered, !keys.dots.contains(where: { $0.key.id == id }) { forgetHovered() }
        // Only if something has asked for them: nothing is made, or announced, for nobody.
        // A changed selection or dragged handle leaves them as they are: they read it when asked.
        if elements != nil, keys.dots != old.dots || keys.handles != old.handles {
            elements = nil
            NSAccessibility.post(element: self, notification: .layoutChanged)
        }
    }

    // MARK: Accessibility

    // The view itself is the graph's strip of time: a group that holds the dots and knobs,
    // whose value is the cursor's time. It offers no press, so a client's click between keys
    // (computer use) comes as a real click, which knows where it landed (`RulerKeysNSView`).
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? { "Curve time ruler" }
    override func accessibilityValue() -> Any? { "\(actions.cursorValue()) seconds" }

    /// Every dot, then every knob, in view or not. Made when asked for: given to SwiftUI as
    /// views they were brought up to date at every redraw.
    override func accessibilityChildren() -> [Any]? { accessibilityElements() }

    func accessibilityElements() -> [NSAccessibilityElement] {
        if let elements { return elements }
        let made: [NSAccessibilityElement] = keys.dots.map { CurveKeyElement(key: $0.key, view: self) }
            + keys.handles.map { CurveHandleElement(id: $0.id, view: self) }
        elements = made
        return made
    }

    /// The dot or knob under a point of the screen, else the graph itself.
    nonisolated override func accessibilityHitTest(_ point: NSPoint) -> Any? {
        let found: Any = onMain { self.element(atScreenPoint: point) }
        return found
    }

    private func element(atScreenPoint point: NSPoint) -> Any {
        guard let window else { return self }
        let inView = convert(window.convertPoint(fromScreen: point), from: nil)
        switch keys.hit(at: CGPoint(x: inView.x + left, y: inView.y)) {
        case .dot(let index): return accessibilityElements()[index]
        case .handle(let index): return accessibilityElements()[keys.dots.count + index]
        case nil: return self
        }
    }

    /// A rectangle of the strip, on screen.
    fileprivate func screenFrame(ofStrip rect: CGRect) -> NSRect {
        guard let window else { return .zero }
        return window.convertToScreen(convert(rect.offsetBy(dx: -left, dy: 0), to: nil))
    }

    fileprivate func screenFrame(ofKey id: UUID) -> NSRect {
        guard let dot = keys.dots.first(where: { $0.key.id == id }) else { return .zero }
        return screenFrame(ofStrip: CurveKeys.frame(around: dot.center, size: CurveKeys.keyHitSize))
    }

    fileprivate func screenFrame(ofHandle id: CurveKeys.Handle.ID) -> NSRect {
        guard let handle = keys.handles.first(where: { $0.id == id }) else { return .zero }
        return screenFrame(ofStrip: CurveKeys.frame(around: handle.position, size: CurveKeys.handleHitSize))
    }
}

/// One key of the plotted setting, as accessibility clients (VoiceOver, computer use) see it:
/// a button that selects it.
nonisolated final class CurveKeyElement: NSAccessibilityElement {
    let key: Timeline.CurveKeyPoint
    private weak var view: CurveKeysNSView?

    init(key: Timeline.CurveKeyPoint, view: CurveKeysNSView) {
        self.key = key
        self.view = view
        super.init()
    }

    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func isAccessibilityEnabled() -> Bool { true }
    override func accessibilityParent() -> Any? { view }
    override func accessibilityLabel() -> String? {
        let key = key, view = view
        return onMain { view?.actions.label(key) }
    }
    override func accessibilityValue() -> Any? {
        let key = key, view = view
        return onMain { view?.actions.value(key) }
    }
    override func isAccessibilitySelected() -> Bool {
        let key = key, view = view
        return onMain { view?.keys.selectedID == key.id }
    }
    override func accessibilityFrame() -> NSRect {
        let key = key, view = view
        return onMain { view?.screenFrame(ofKey: key.id) ?? .zero }
    }
    override func accessibilityPerformPress() -> Bool {
        let key = key, view = view
        return onMain {
            guard let view else { return false }
            view.actions.select(key)
            return true
        }
    }
}

/// One handle's knob, as accessibility clients see it: named, with its place, and no more (a
/// handle is shaped by dragging, or with the control channel's `key handle`).
nonisolated final class CurveHandleElement: NSAccessibilityElement {
    let id: CurveKeys.Handle.ID
    private weak var view: CurveKeysNSView?

    init(id: CurveKeys.Handle.ID, view: CurveKeysNSView) {
        self.id = id
        self.view = view
        super.init()
    }

    override func accessibilityRole() -> NSAccessibility.Role? { .handle }
    override func accessibilityParent() -> Any? { view }
    override func accessibilityLabel() -> String? {
        id.side == .outgoing ? "Outgoing Curve Handle" : "Incoming Curve Handle"
    }
    override func accessibilityFrame() -> NSRect {
        let id = id, view = view
        return onMain { view?.screenFrame(ofHandle: id) ?? .zero }
    }
}
