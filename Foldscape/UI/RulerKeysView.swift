import AppKit
import SwiftUI

/// What the keys view tells the ruler: the pointer's clicks, drags and rests, and what an
/// accessibility client asks of a key. The ruler (`TimelineRuler`) does the work.
struct RulerKeyActions {
    /// A press or drag on the ruler away from any key, at `x` in the strip's own points.
    var scrub: (_ x: CGFloat) -> Void = { _ in }
    var scrubEnded: () -> Void = {}
    /// The pressed key, as it was when pressed, and how far sideways the pointer has gone since.
    var keyDragged: (Timeline.Moment, KeyRow, _ translation: CGFloat) -> Void = { _, _, _ in }
    /// The button came up: the end of a drag, or a click if the key was never dragged.
    var keyReleased: (Timeline.Moment, KeyRow) -> Void = { _, _ in }
    /// The pressed key went with the button still down (Delete Key, Undo), or the view did.
    var keyDragCancelled: () -> Void = {}
    /// The key the pointer rests on, or nil when it leaves one.
    var hover: ((key: Timeline.Moment, row: KeyRow)?) -> Void = { _ in }
    /// The key's right-click menu, built when it is asked for.
    var menu: (Timeline.Moment, KeyRow) -> NSMenu? = { _, _ in nil }
    /// What the key changes, as its tooltip says it: VoiceOver's help text, worked out when asked.
    var help: (Timeline.Moment, KeyRow) -> String = { _, _ in "" }
    var select: (Timeline.Moment, KeyRow) -> Void = { _, _ in }
    /// Moves the key by so many seconds.
    var nudge: (Timeline.Moment, KeyRow, Double) -> Void = { _, _, _ in }
    var setEasing: (Timeline.Easing, Timeline.Moment, KeyRow) -> Void = { _, _, _ in }
    var duplicate: (Timeline.Moment, KeyRow) -> Void = { _, _ in }
    var delete: (Timeline.Moment, KeyRow) -> Void = { _, _ in }
    /// The cursor's time, as the time ruler's accessibility value.
    var cursorValue: () -> String = { "" }
    /// Moves the cursor by so many seconds.
    var nudgeCursor: (Double) -> Void = { _ in }
}

/// Every key on the ruler's rows as one view: it draws the keys in view as one picture and
/// takes the pointer for the whole ruler, finding the key under it from the keys' times.
///
/// One AppKit view and not a SwiftUI view per key: with a view each, a redraw's cost grew with
/// the number of keys (a cursor move took 0.13 s on a clip of 973 key times), and so did each
/// key's accessibility element, which SwiftUI brings up to date at every redraw while a client
/// is attached (3.3 s). AppKit asks a view for its accessibility children and a menu only
/// when something wants them.
struct RulerKeysView: NSViewRepresentable {
    let keys: RulerKeys
    /// Where in the strip this view's left edge is: it covers the part in view only, since a
    /// zoomed ruler can be wider than one layer may be drawn.
    let left: CGFloat
    let actions: RulerKeyActions

    func makeNSView(context: Context) -> RulerKeysNSView { RulerKeysNSView() }

    func updateNSView(_ view: RulerKeysNSView, context: Context) {
        view.actions = actions
        view.left = left
        view.keys = keys
    }

    static func dismantleNSView(_ view: RulerKeysNSView, coordinator: ()) {
        view.cancelPress()
    }
}

final class RulerKeysNSView: NSView {
    var actions = RulerKeyActions()
    var left: CGFloat = 0 {
        didSet { if left != oldValue { needsDisplay = true } }
    }
    var keys = RulerKeys() {
        didSet {
            guard keys != oldValue else { return }
            needsDisplay = true
            if keys.rows != oldValue.rows || keys.keys != oldValue.keys { keysChanged() }
        }
    }

    /// What the mouse button went down on.
    private enum Press {
        case ruler
        /// The key as it was when pressed, and where in the window the pointer was then: the
        /// key moves under the pointer, so the drag is measured in the window's points.
        case key(Timeline.Moment, KeyRow, startX: CGFloat)
    }
    private var press: Press?
    private var hovered: (id: Timeline.Moment.ID, row: KeyRow)?
    /// The accessibility children, made when first asked for and kept until the keys change.
    private var elements: [NSAccessibilityElement]?

    override var isFlipped: Bool { true }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let plain = NSColor.labelColor.usingColorSpace(.deviceRGB) ?? .labelColor
        let plainColour = plain.withAlphaComponent(plain.alphaComponent * 0.75).cgColor
        let selectedColour = NSColor.controlAccentColor.cgColor
        context.translateBy(x: -left, y: 0)
        context.setLineWidth(1.2)
        for row in keys.keys.indices {
            for index in keys.indices(inRow: row, from: left + dirtyRect.minX, to: left + dirtyRect.maxX) {
                let place = RulerKeys.Place(row: row, index: index)
                let key = keys.key(at: place)
                let colour = keys.isSelected(place) ? selectedColour : plainColour
                context.addPath(KeyMark(easing: key.easing).path(in: keys.frame(of: place, size: RulerKeys.keySize)).cgPath)
                // Filled, or hollow for a key that changes nothing.
                if key.changes {
                    context.setFillColor(colour)
                    context.fillPath()
                } else {
                    context.setStrokeColor(colour)
                    context.strokePath()
                }
            }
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

    private func place(at event: NSEvent) -> RulerKeys.Place? { keys.place(at: stripPoint(event)) }

    override func mouseDown(with event: NSEvent) {
        // A press still open had its mouse-up lost (a dialog or another app took the mouse):
        // close it first, or its drag's undo step would stay open under this one.
        if case .key = press { actions.keyDragCancelled() }
        press = nil
        if let place = place(at: event) {
            press = .key(keys.key(at: place), keys.rows[place.row], startX: event.locationInWindow.x)
        } else {
            press = .ruler
            actions.scrub(stripPoint(event).x)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        switch press {
        case .ruler: actions.scrub(stripPoint(event).x)
        case .key(let key, let row, let startX): actions.keyDragged(key, row, event.locationInWindow.x - startX)
        case nil: break
        }
    }

    override func mouseUp(with event: NSEvent) {
        let ended = press
        press = nil
        switch ended {
        case .ruler: actions.scrubEnded()
        case .key(let key, let row, _): actions.keyReleased(key, row)
        case nil: break
        }
    }

    /// Ends a press whose key or view went with the button still down: without it the drag's
    /// undo step would stay open and later edits would record none. The ruler hears of it a
    /// moment later: this runs while SwiftUI is updating or removing the view (`updateNSView`,
    /// `dismantleNSView`), when the ruler's own state must not be written.
    func cancelPress() {
        let actions = actions
        if case .key = press { DispatchQueue.main.async { actions.keyDragCancelled() } }
        press = nil
        forgetHovered()
    }

    /// The hovered key went while SwiftUI was updating the view: told to the ruler a moment
    /// later, as in `cancelPress`.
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
    /// go to it and never come here, so the drag ends now, as the Curve Editor's keys view ends
    /// its own (`CurveKeysNSView`). Left open until the next press on the ruler, the drag's undo
    /// step swallowed every edit made meanwhile.
    @objc func windowResignedKey(_ notification: Notification) {
        cancelPress()
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let place = place(at: event) else { return nil }
        return actions.menu(keys.key(at: place), keys.rows[place.row])
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect],
                                       owner: self))
    }

    override func mouseEntered(with event: NSEvent) { setHovered(place(at: event)) }
    override func mouseMoved(with event: NSEvent) { setHovered(place(at: event)) }
    override func mouseExited(with event: NSEvent) { setHovered(nil) }

    private func setHovered(_ place: RulerKeys.Place?) {
        let new = place.map { (id: keys.key(at: $0).id, row: keys.rows[$0.row]) }
        guard new?.id != hovered?.id || new?.row != hovered?.row else { return }
        hovered = new
        actions.hover(place.map { (keys.key(at: $0), keys.rows[$0.row]) })
    }

    /// The rows or their keys changed: a pressed or hovered key may be gone, and the
    /// accessibility children are out of date.
    private func keysChanged() {
        if case .key(let key, let row, _) = press, keys.place(of: key.id, on: row) == nil { cancelPress() }
        if let hovered, keys.place(of: hovered.id, on: hovered.row) == nil { forgetHovered() }
        // Only if something has asked for them: nothing is made, or announced, for nobody.
        if elements != nil {
            elements = nil
            NSAccessibility.post(element: self, notification: .layoutChanged)
        }
    }

    // MARK: Accessibility

    // The view itself is the time ruler: a group that holds the keys, whose value is the
    // cursor's time. It offers no press, so a client's click between keys (computer use) comes
    // as a real click, which knows where it landed; a child element for the ruler, tried
    // first, was pressed instead and the cursor stayed where it was.
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? { "Time ruler" }
    override func accessibilityValue() -> Any? { "\(actions.cursorValue()) seconds" }
    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        [("Move Cursor 0.1 Seconds Later", 0.1), ("Move Cursor 0.1 Seconds Earlier", -0.1)].map { name, step in
            NSAccessibilityCustomAction(name: name) { [weak self] in
                MainActor.assumeIsolated {
                    self?.actions.nudgeCursor(step)
                    return self != nil
                }
            }
        }
    }

    /// Every key row by row, in view or not. Made when asked for: given to SwiftUI as views
    /// they were brought up to date at every redraw.
    override func accessibilityChildren() -> [Any]? { accessibilityElements() }

    func accessibilityElements() -> [NSAccessibilityElement] {
        if let elements { return elements }
        var made: [NSAccessibilityElement] = []
        for (rowIndex, row) in keys.rows.enumerated() {
            made += keys.keys[rowIndex].map { RulerKeyElement(key: $0, row: row, view: self) }
        }
        elements = made
        return made
    }

    /// The key under a point of the screen, else the ruler itself: a click on the ruler is
    /// never taken for a click on a key.
    nonisolated override func accessibilityHitTest(_ point: NSPoint) -> Any? {
        let found: Any = onMain { self.element(atScreenPoint: point) }
        return found
    }

    private func element(atScreenPoint point: NSPoint) -> Any {
        guard let window else { return self }
        let inView = convert(window.convertPoint(fromScreen: point), from: nil)
        guard let place = keys.place(at: CGPoint(x: inView.x + left, y: inView.y)) else { return self }
        return accessibilityElements()[keys.keys[..<place.row].reduce(0) { $0 + $1.count } + place.index]
    }

    /// A rectangle of the strip, on screen.
    fileprivate func screenFrame(ofStrip rect: CGRect) -> NSRect {
        guard let window else { return .zero }
        return window.convertToScreen(convert(rect.offsetBy(dx: -left, dy: 0), to: nil))
    }
}

/// AppKit declares an accessibility element's methods without an actor, and calls them on the
/// main thread: this runs `body` there as main-actor code and hands back what it made. The
/// elements below hand it their parts (`let key = key`), not themselves: the parts may cross to
/// the main actor, an `NSAccessibilityElement` may not. The Curve Editor's keys view
/// (`CurveKeysView`) uses it too.
nonisolated func onMain<T>(_ body: @MainActor () -> T) -> T {
    nonisolated(unsafe) var result: T?
    MainActor.assumeIsolated { result = body() }
    return result!
}

/// One key, as accessibility clients (VoiceOver, computer use) see it: a button that selects
/// it, adjustable by a tenth of a second, with the actions of its right-click menu.
nonisolated final class RulerKeyElement: NSAccessibilityElement {
    let key: Timeline.Moment
    let row: KeyRow
    private weak var view: RulerKeysNSView?

    init(key: Timeline.Moment, row: KeyRow, view: RulerKeysNSView) {
        self.key = key
        self.row = row
        self.view = view
        super.init()
    }

    /// Runs `body` with the view's actions and this key; false when the view is gone.
    private func act(_ body: @MainActor (RulerKeyActions, Timeline.Moment, KeyRow) -> Void) -> Bool {
        let key = key, row = row, view = view
        return onMain {
            guard let view else { return false }
            body(view.actions, key, row)
            return true
        }
    }

    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func isAccessibilityEnabled() -> Bool { true }
    override func accessibilityParent() -> Any? { view }
    override func accessibilityLabel() -> String? {
        let key = key, row = row
        return onMain { "\(row.keyName) at \(TimelineRuler.label(key.time)) seconds" }
    }
    override func accessibilityValue() -> Any? {
        let easing = key.easing
        return onMain { easing.name }
    }
    override func accessibilityHelp() -> String? {
        let key = key, row = row, view = view
        return onMain { view?.actions.help(key, row) }
    }
    override func isAccessibilitySelected() -> Bool {
        let key = key, row = row, view = view
        return onMain { view?.keys.selectedRow == row && view?.keys.selectedID == key.id }
    }

    override func accessibilityFrame() -> NSRect {
        let key = key, row = row, view = view
        return onMain {
            guard let view, let place = view.keys.place(of: key.id, on: row) else { return .zero }
            return view.screenFrame(ofStrip: view.keys.frame(of: place))
        }
    }

    override func accessibilityPerformPress() -> Bool { act { $0.select($1, $2) } }
    override func accessibilityPerformIncrement() -> Bool { act { $0.nudge($1, $2, 0.1) } }
    override func accessibilityPerformDecrement() -> Bool { act { $0.nudge($1, $2, -0.1) } }

    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        let easings = Timeline.Easing.allCases.map { easing in
            NSAccessibilityCustomAction(name: onMain { easing.name }) { [weak self] in
                self?.act { $0.setEasing(easing, $1, $2) } ?? false
            }
        }
        // The two moves are listed too: a client offers increment and decrement on a slider
        // or a stepper, not always on a button.
        return easings + [
            NSAccessibilityCustomAction(name: "Move 0.1 Seconds Later") { [weak self] in self?.act { $0.nudge($1, $2, 0.1) } ?? false },
            NSAccessibilityCustomAction(name: "Move 0.1 Seconds Earlier") { [weak self] in self?.act { $0.nudge($1, $2, -0.1) } ?? false },
            NSAccessibilityCustomAction(name: "Duplicate Key") { [weak self] in self?.act { $0.duplicate($1, $2) } ?? false },
            NSAccessibilityCustomAction(name: "Delete Key") { [weak self] in self?.act { $0.delete($1, $2) } ?? false },
        ]
    }
}
