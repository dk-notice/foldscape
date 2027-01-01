import AppKit
import Testing
@testable import Foldscape

/// The Curve Editor's key dots and handle knobs as one view (the bug session on a Curve Editor
/// with many keys): what is under a point, which dots and knobs a stretch of the graph shows,
/// what a press, a drag, a double-click and a vanished key tell the editor, and the dots and
/// knobs as accessibility children. Clicked, dragged and read through computer use on the built
/// app (`docs/features/timeline-and-video.md`, "Not verified").
@Suite(.tags(.model))
@MainActor
struct CurveKeysTests {
    private static func key(_ index: Int, time: Double, custom: Bool = false) -> Timeline.CurveKeyPoint {
        Timeline.CurveKeyPoint(id: UUID(), index: index, time: time, value: Double(index), easing: .steady,
                               inHandle: nil, outHandle: custom ? CurveHandle(dx: 0.5, dy: 0.5) : nil, isAbsent: false)
    }

    /// Dots at (100, 60), (200, 120), (208, 124) and (400, 60), and the first key's outgoing
    /// handle with its knob at (150, 90), halfway along its segment.
    private static func keys() -> CurveKeys {
        let centers = [CGPoint(x: 100, y: 60), CGPoint(x: 200, y: 120), CGPoint(x: 208, y: 124), CGPoint(x: 400, y: 60)]
        let dots = centers.enumerated().map { CurveKeys.Dot(key: key($0.offset, time: Double($0.offset), custom: $0.offset == 0), center: $0.element) }
        let handle = CurveKeys.Handle(id: .init(keyID: dots[0].key.id, side: .outgoing), handle: CurveHandle(dx: 0.5, dy: 0.5),
                                      key: centers[0], position: CGPoint(x: 150, y: 90), segmentDx: 100, segmentDy: 60, isSelected: false)
        return CurveKeys(dots: dots, handles: [handle])
    }

    // MARK: Finding a dot or a knob

    @Test func whatIsUnderAPointIsTheNearestDotThenAKnob() {
        let keys = Self.keys()
        let reach = CurveKeys.keyHitSize / 2
        #expect(keys.hit(at: CGPoint(x: 100, y: 60)) == .dot(0))
        // Anywhere in the click target, which is bigger than the mark; not beyond it, sideways or up.
        #expect(keys.hit(at: CGPoint(x: 400 + reach - 0.5, y: 60 - reach + 0.5)) == .dot(3))
        #expect(keys.hit(at: CGPoint(x: 400 + reach + 0.5, y: 60)) == nil)
        #expect(keys.hit(at: CGPoint(x: 400, y: 60 + reach + 0.5)) == nil)
        // Two dots 8 points apart: their targets overlap, and the nearer one is meant.
        #expect(keys.hit(at: CGPoint(x: 202, y: 121)) == .dot(1))
        #expect(keys.hit(at: CGPoint(x: 206, y: 123)) == .dot(2))
        // The knob, within its own smaller target; a dot over a knob wins.
        #expect(keys.hit(at: CGPoint(x: 150, y: 90)) == .handle(0))
        #expect(keys.hit(at: CGPoint(x: 150 + CurveKeys.handleHitSize / 2 + 0.5, y: 90)) == nil)
        var covered = keys
        covered.dots.insert(CurveKeys.Dot(key: Self.key(9, time: 0.5), center: CGPoint(x: 152, y: 92)), at: 1)
        #expect(covered.hit(at: CGPoint(x: 150, y: 90)) == .dot(1))
        // Between them all: the graph.
        #expect(keys.hit(at: CGPoint(x: 300, y: 90)) == nil)
    }

    /// What keeps a redraw from costing more on a long clip: only the dots and knobs near the
    /// stretch drawn are gone through, however many the setting has.
    @Test func aStretchOfTheGraphHoldsOnlyTheDotsAndKnobsThatReachIntoIt() {
        // 5,000 keys 50 points apart, each with an outgoing handle a third along its segment.
        let dots = (0..<5000).map { CurveKeys.Dot(key: Self.key($0, time: Double($0)), center: CGPoint(x: 50 * CGFloat($0), y: 100)) }
        let handles = dots.dropLast().map { dot in
            CurveKeys.Handle(id: .init(keyID: dot.key.id, side: .outgoing), handle: .steady, key: dot.center,
                             position: CGPoint(x: dot.center.x + 50 / 3, y: 100), segmentDx: 50, segmentDy: 0, isSelected: false)
        }
        let keys = CurveKeys(dots: dots, handles: handles)
        #expect(keys.dotIndices(from: 100_000, to: 101_000) == 2000..<2021)
        // A dot just outside whose click target reaches in is still drawn.
        #expect(keys.dotIndices(from: 100_005, to: 100_020) == 2000..<2001)
        #expect(keys.dotIndices(from: 100_015, to: 100_020).isEmpty)
        // The knobs of the segments that reach into the stretch, and the one ending just before it.
        #expect(keys.handleIndices(from: 100_000, to: 100_020) == 1999..<2001)
        #expect(keys.hit(at: CGPoint(x: 100_000 + 50 / 3, y: 100)) == .handle(2000))
    }

    // MARK: The view

    /// What the view told the editor, in order.
    private final class Log {
        var events: [String] = []
    }

    /// The keys view in a window that is never shown, 500 × 176 points with the strip's left
    /// edge at its own, reporting to `log`.
    private static func view(_ keys: CurveKeys, log: Log) -> (CurveKeysNSView, NSWindow) {
        let size = NSSize(width: 500, height: 176)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let view = CurveKeysNSView(frame: NSRect(origin: .zero, size: size))
        window.contentView?.addSubview(view)
        view.keys = keys
        view.actions = CurveKeyActions(
            scrub: { log.events.append("scrub \($0)") },
            scrubEnded: { log.events.append("scrub ended") },
            insert: { log.events.append("insert \($0.x) \($0.y)") },
            keyDragged: { log.events.append("drag key \($0.index) by \($1.width) \($1.height)") },
            keyReleased: { log.events.append("release key \($0.index)") },
            keyDragCancelled: { log.events.append("cancel key") },
            handleDragged: { log.events.append("drag \($0.side) handle by \($1.width) \($1.height)") },
            handleReleased: { log.events.append("release handle") },
            handleDragCancelled: { log.events.append("cancel handle") },
            select: { log.events.append("select key \($0.index)") },
            label: { "Key \($0.index)" },
            value: { "\($0.value)" },
            cursorValue: { "2.5" })
        return (view, window)
    }

    private static func mouse(_ type: NSEvent.EventType, at stripPoint: CGPoint, in view: NSView, clicks: Int = 1) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(with: type, location: view.convert(stripPoint, to: nil), modifierFlags: [], timestamp: 0,
                                        windowNumber: view.window?.windowNumber ?? 0, context: nil, eventNumber: 0,
                                        clickCount: clicks, pressure: 1))
    }

    private static func gesture(_ view: NSView, from start: CGPoint, to end: CGPoint, clicks: Int = 1) throws {
        view.mouseDown(with: try mouse(.leftMouseDown, at: start, in: view, clicks: clicks))
        if end != start { view.mouseDragged(with: try mouse(.leftMouseDragged, at: end, in: view, clicks: clicks)) }
        view.mouseUp(with: try mouse(.leftMouseUp, at: end, in: view, clicks: clicks))
    }

    /// A drag is told as the pointer's way since the press, right and down being positive as
    /// the graph is drawn, whichever way the window counts.
    @Test func aPressIsTheDotsOrTheKnobsAndElsewhereMovesTheCursor() throws {
        let log = Log()
        let (view, _) = Self.view(Self.keys(), log: log)
        // The last dot, dragged 12 points left and 5 down.
        try Self.gesture(view, from: CGPoint(x: 404, y: 62), to: CGPoint(x: 392, y: 67))
        #expect(log.events == ["drag key 3 by -12.0 5.0", "release key 3"])
        // A click that never moves is still the key's to end: the editor takes it as a selection.
        log.events = []
        try Self.gesture(view, from: CGPoint(x: 100, y: 60), to: CGPoint(x: 100, y: 60))
        #expect(log.events == ["release key 0"])
        // The knob, dragged 6 right and 4 up.
        log.events = []
        try Self.gesture(view, from: CGPoint(x: 150, y: 90), to: CGPoint(x: 156, y: 86))
        #expect(log.events == ["drag outgoing handle by 6.0 -4.0", "release handle"])
        // Away from them all: the cursor goes there and follows.
        log.events = []
        try Self.gesture(view, from: CGPoint(x: 300, y: 90), to: CGPoint(x: 320, y: 40))
        #expect(log.events == ["scrub 300.0", "scrub 320.0", "scrub ended"])
        // A double-click there adds a key where it landed; on a dot it adds none.
        log.events = []
        try Self.gesture(view, from: CGPoint(x: 300, y: 90), to: CGPoint(x: 300, y: 90), clicks: 2)
        #expect(log.events == ["scrub 300.0", "scrub ended", "insert 300.0 90.0"])
        log.events = []
        try Self.gesture(view, from: CGPoint(x: 100, y: 60), to: CGPoint(x: 100, y: 60), clicks: 2)
        #expect(log.events == ["release key 0"])
        // A click on a dot and a quick one beside it is no double-click on the graph.
        log.events = []
        try Self.gesture(view, from: CGPoint(x: 100, y: 60), to: CGPoint(x: 100, y: 60))
        try Self.gesture(view, from: CGPoint(x: 112, y: 60), to: CGPoint(x: 112, y: 60), clicks: 2)
        #expect(log.events == ["release key 0", "scrub 112.0", "scrub ended"])
    }

    /// Delete Key or Undo with the button still down: the editor must hear of it, or the drag's
    /// undo step stays open and later edits record none. So must it of a press whose mouse-up
    /// never came, when the next press begins.
    @Test func aPressedDotOrKnobThatGoesEndsItsDragOnce() async throws {
        let log = Log()
        var keys = Self.keys()
        let (view, window) = Self.view(keys, log: log)
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: CGPoint(x: 400, y: 60), in: view))
        // Another key going, the pressed one moving, or the selection changing, is not the pressed key going.
        keys.dots.remove(at: 1)
        keys.dots[2].center.x = 420
        keys.selectedID = keys.dots[0].key.id
        view.keys = keys
        #expect(log.events.isEmpty)
        keys.dots.removeLast()
        view.keys = keys
        // Told a moment later, not while SwiftUI is updating the view.
        #expect(log.events.isEmpty)
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        #expect(log.events == ["cancel key"])
        // The rest of the gesture is nobody's.
        view.mouseDragged(with: try Self.mouse(.leftMouseDragged, at: CGPoint(x: 380, y: 60), in: view))
        view.mouseUp(with: try Self.mouse(.leftMouseUp, at: CGPoint(x: 380, y: 60), in: view))
        #expect(log.events == ["cancel key"])
        // A pressed knob whose handle no longer shows (its segment went flat, its key went).
        log.events = []
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: CGPoint(x: 150, y: 90), in: view))
        keys.handles = []
        view.keys = keys
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        #expect(log.events == ["cancel handle"])
        // A press with no mouse-up after it, then another press: the first is closed at once.
        log.events = []
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: CGPoint(x: 100, y: 60), in: view))
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: CGPoint(x: 300, y: 90), in: view))
        #expect(log.events == ["cancel key", "scrub 300.0"])
        // An alert or another app taking the keyboard mid-drag may keep the mouse-up: the drag ends then.
        view.mouseUp(with: try Self.mouse(.leftMouseUp, at: CGPoint(x: 300, y: 90), in: view))
        log.events = []
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: CGPoint(x: 100, y: 60), in: view))
        // Told straight to the view, not posted: a posted notice reaches everything in the test
        // host that watches windows. With it posted, two full runs failed in
        // `ControlRegisterViewTests` (a popover that never opened); without it they pass.
        view.windowResignedKey(Notification(name: NSWindow.didResignKeyNotification, object: window))
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        #expect(log.events == ["cancel key"])
    }

    /// VoiceOver and computer use reach every dot and knob through these: each dot a button
    /// with its name, its value and a press that selects it, made once and kept while the keys stay.
    @Test func everyDotAndKnobIsAnAccessibilityChildKeptUntilTheKeysChange() throws {
        let log = Log()
        var keys = Self.keys()
        let (view, window) = Self.view(keys, log: log)
        let children = view.accessibilityElements()
        #expect(children.map { $0.accessibilityLabel() } == ["Key 0", "Key 1", "Key 2", "Key 3", "Outgoing Curve Handle"])
        let last = try #require(children[3] as? CurveKeyElement)
        #expect(last.accessibilityRole() == .button)
        #expect(last.accessibilityValue() as? String == "3.0")
        #expect(last.accessibilityPerformPress())
        #expect(log.events == ["select key 3"])
        // The element at a point of the screen is the dot or knob there, else the graph itself.
        let onScreen = { (point: CGPoint) in window.convertPoint(toScreen: view.convert(point, to: nil)) }
        #expect(view.accessibilityHitTest(onScreen(CGPoint(x: 400, y: 60))) as? NSAccessibilityElement === last)
        #expect(view.accessibilityHitTest(onScreen(CGPoint(x: 150, y: 90))) as? NSAccessibilityElement === children[4])
        #expect(view.accessibilityHitTest(onScreen(CGPoint(x: 300, y: 90))) as? NSView === view)
        #expect(view.accessibilityLabel() == "Curve time ruler")
        #expect(view.accessibilityValue() as? String == "2.5 seconds")
        #expect(last.accessibilityFrame().contains(onScreen(CGPoint(x: 400, y: 60))))
        #expect(children[4].accessibilityFrame().contains(onScreen(CGPoint(x: 150, y: 90))))
        // A new selection changes no key: the same elements answer, and say which is selected.
        keys.selectedID = last.key.id
        view.keys = keys
        #expect(view.accessibilityElements().first === children.first)
        #expect(last.isAccessibilitySelected())
        #expect(!(children[0].isAccessibilitySelected()))
        // A key gone: the list is made again, without it.
        keys.dots.removeFirst()
        view.keys = keys
        #expect(view.accessibilityElements().count == children.count - 1)
    }
}
