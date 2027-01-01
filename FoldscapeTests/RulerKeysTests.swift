import AppKit
import Testing
@testable import Foldscape

/// The ruler's keys as one view (the second session on a Timeline with many keys): which key is
/// under a point, which keys a stretch of the ruler shows, what a press, a drag and a vanished
/// key tell the ruler, and the keys as accessibility children. Clicked, dragged and read through
/// computer use on the built app (`docs/features/timeline-and-video.md`, "Not verified").
@Suite(.tags(.model))
@MainActor
struct RulerKeysTests {
    /// Ten seconds at 40 points a second: a key at `t` seconds is drawn at 8 + 40 t points.
    private static let scale = TimeScale(width: 416, length: 10)
    private static let rows: [KeyRow] = [.allKeys, .lane(.camera)]

    private static func moment(_ time: Double) -> Timeline.Moment {
        Timeline.Moment(id: UUID(), time: time, easing: .steady)
    }

    /// All keys at 1, 2, 2.2 and 6 s; Camera at 2 and 9 s.
    private static func keys() -> RulerKeys {
        RulerKeys(rows: rows, keys: [[1, 2, 2.2, 6].map(moment), [2, 9].map(moment)], scale: scale)
    }

    private static func point(_ time: Double, row: Int, dx: CGFloat = 0, dy: CGFloat = 0) -> CGPoint {
        CGPoint(x: scale.x(time) + dx, y: TimelineRuler.rowY(row) + dy)
    }

    // MARK: Finding a key

    @Test func theKeyUnderAPointIsTheNearestOneOnThatRow() {
        let keys = Self.keys()
        let reach = RulerKeys.hitSize / 2
        #expect(keys.place(at: Self.point(1, row: 0)) == .init(row: 0, index: 0))
        // Anywhere in the click target, which is bigger than the mark; not beyond it.
        #expect(keys.place(at: Self.point(6, row: 0, dx: reach - 0.5, dy: 0.5 - reach)) == .init(row: 0, index: 3))
        #expect(keys.place(at: Self.point(6, row: 0, dx: reach + 0.5)) == nil)
        // 2 and 2.2 s are 8 points apart, so their targets overlap: the nearer one is meant.
        #expect(keys.place(at: Self.point(2, row: 0, dx: 3)) == .init(row: 0, index: 1))
        #expect(keys.place(at: Self.point(2, row: 0, dx: 5)) == .init(row: 0, index: 2))
        // The same time on the row below is that row's key, and a row has only its own keys.
        #expect(keys.place(at: Self.point(2, row: 1)) == .init(row: 1, index: 0))
        #expect(keys.place(at: Self.point(6, row: 1)) == nil)
        // The band of seconds above the rows, and below the last row, hold no key.
        #expect(keys.place(at: CGPoint(x: Self.scale.x(1), y: TimelineRuler.rulerHeight / 2)) == nil)
        #expect(keys.place(at: Self.point(9, row: 2)) == nil)
    }

    /// What keeps a redraw from costing more on a long clip: only the keys near the stretch
    /// drawn are gone through, however many the row has.
    @Test func aStretchOfTheRulerHoldsOnlyTheKeysThatReachIntoIt() {
        let times = (0..<5000).map { Double($0) * 0.05 }
        let scale = TimeScale(width: 250 * 1000 + 16, length: 250)  // 1000 points a second
        let keys = RulerKeys(rows: [.allKeys], keys: [times.map(Self.moment)], scale: scale)
        // 100 to 101 s: the keys from 100 to 101 s, 50 points apart, and none whose mark ends before it.
        let shown = keys.indices(inRow: 0, from: scale.x(100), to: scale.x(101))
        #expect(shown == 2000..<2021)
        // A key just outside whose click target reaches in is still drawn.
        #expect(keys.indices(inRow: 0, from: scale.x(100) + 5, to: scale.x(100) + 20) == 2000..<2001)
        #expect(keys.indices(inRow: 0, from: scale.x(100) + 15, to: scale.x(100) + 20).isEmpty)
    }

    // MARK: The view

    /// What the view told the ruler, in order.
    private final class Log {
        var events: [String] = []
    }

    /// The keys view in a window that is never shown, 416 × 68 points with the strip's left edge
    /// at its own, reporting to `log`.
    private static func view(_ keys: RulerKeys, log: Log) -> (RulerKeysNSView, NSWindow) {
        let size = NSSize(width: scale.width, height: TimelineRuler.height(rows: keys.rows.count))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let view = RulerKeysNSView(frame: NSRect(origin: .zero, size: size))
        window.contentView?.addSubview(view)
        view.keys = keys
        func name(_ key: Timeline.Moment, _ row: KeyRow) -> String { "\(row.title) \(key.time)" }
        view.actions = RulerKeyActions(
            scrub: { log.events.append("scrub \($0)") },
            scrubEnded: { log.events.append("scrub ended") },
            keyDragged: { log.events.append("drag \(name($0, $1)) by \($2)") },
            keyReleased: { log.events.append("release \(name($0, $1))") },
            keyDragCancelled: { log.events.append("cancel") },
            help: { "What \(name($0, $1)) changes" },
            select: { log.events.append("select \(name($0, $1))") })
        return (view, window)
    }

    private static func mouse(_ type: NSEvent.EventType, at stripPoint: CGPoint, in view: NSView) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(with: type, location: view.convert(stripPoint, to: nil), modifierFlags: [], timestamp: 0,
                                        windowNumber: view.window?.windowNumber ?? 0, context: nil, eventNumber: 0,
                                        clickCount: 1, pressure: 1))
    }

    @Test func aPressOnAKeyIsThatKeysAndAPressElsewhereMovesTheCursor() throws {
        let log = Log()
        let (view, _) = Self.view(Self.keys(), log: log)
        // On the Camera key at 9 s, dragged 12 points left, then let go.
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: Self.point(9, row: 1, dx: 4), in: view))
        view.mouseDragged(with: try Self.mouse(.leftMouseDragged, at: Self.point(9, row: 1, dx: -8), in: view))
        view.mouseUp(with: try Self.mouse(.leftMouseUp, at: Self.point(9, row: 1, dx: -8), in: view))
        #expect(log.events == ["drag Camera 9.0 by -12.0", "release Camera 9.0"])
        // Between keys, on a row or on the band of seconds: the cursor goes there and follows.
        log.events = []
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: Self.point(4, row: 0), in: view))
        view.mouseDragged(with: try Self.mouse(.leftMouseDragged, at: Self.point(4.5, row: 1), in: view))
        view.mouseUp(with: try Self.mouse(.leftMouseUp, at: Self.point(4.5, row: 1), in: view))
        #expect(log.events == ["scrub \(Self.scale.x(4))", "scrub \(Self.scale.x(4.5))", "scrub ended"])
    }

    /// Delete Key or Undo with the button still down: the ruler must hear of it, or the drag's
    /// undo step stays open and later edits record none. So must it of a press whose mouse-up
    /// never came, when the next press begins.
    @Test func aPressedKeyThatGoesEndsItsDragOnce() async throws {
        let log = Log()
        var keys = Self.keys()
        let (view, _) = Self.view(keys, log: log)
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: Self.point(9, row: 1), in: view))
        // Another key going, or the selection changing, is not the pressed key going.
        keys.keys[0].removeFirst()
        keys.selectedRow = .allKeys
        view.keys = keys
        #expect(log.events.isEmpty)
        keys.keys[1].removeLast()
        view.keys = keys
        // Told a moment later, not while SwiftUI is updating the view: after what is already
        // waiting on the main queue.
        #expect(log.events.isEmpty)
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        #expect(log.events == ["cancel"])
        // The rest of the gesture is nobody's.
        view.mouseDragged(with: try Self.mouse(.leftMouseDragged, at: Self.point(8, row: 1), in: view))
        view.mouseUp(with: try Self.mouse(.leftMouseUp, at: Self.point(8, row: 1), in: view))
        #expect(log.events == ["cancel"])
        // A press with no mouse-up after it, then another press: the first is closed at once.
        log.events = []
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: Self.point(2, row: 1), in: view))
        view.mouseDown(with: try Self.mouse(.leftMouseDown, at: Self.point(2, row: 0), in: view))
        #expect(log.events == ["cancel"])
    }

    /// VoiceOver and computer use reach every key through these: each key a button with its
    /// name, its help text and a press that selects it, made once and kept while the keys stay.
    @Test func everyKeyIsAnAccessibilityChildKeptUntilTheKeysChange() throws {
        let log = Log()
        var keys = Self.keys()
        let (view, window) = Self.view(keys, log: log)
        let children = view.accessibilityElements()
        #expect(children.map { $0.accessibilityLabel() } == [
            "Key at 1 seconds", "Key at 2 seconds", "Key at 2.2 seconds", "Key at 6 seconds",
            "Camera key at 2 seconds", "Camera key at 9 seconds"])
        let cameraKey = try #require(children[5] as? RulerKeyElement)
        #expect(cameraKey.accessibilityRole() == .button)
        #expect(cameraKey.accessibilityHelp() == "What Camera 9.0 changes")
        #expect(cameraKey.accessibilityPerformPress())
        #expect(log.events == ["select Camera 9.0"])
        // The element at a point of the screen is the key there, else the ruler itself.
        let onScreen = { (point: CGPoint) in window.convertPoint(toScreen: view.convert(point, to: nil)) }
        #expect(view.accessibilityHitTest(onScreen(Self.point(9, row: 1))) as? NSAccessibilityElement === cameraKey)
        #expect(view.accessibilityHitTest(onScreen(Self.point(5, row: 1))) as? NSView === view)
        #expect(view.accessibilityLabel() == "Time ruler")
        #expect(cameraKey.accessibilityFrame().contains(onScreen(Self.point(9, row: 1))))
        // A cursor move or a new selection changes no key: the same elements answer, and say which is selected.
        keys.selectedRow = .lane(.camera)
        keys.selectedID = cameraKey.key.id
        view.keys = keys
        #expect(view.accessibilityElements().first === children.first)
        #expect(cameraKey.isAccessibilitySelected())
        #expect(!(children[4].isAccessibilitySelected()))
        // A key gone: the list is made again, without it.
        keys.keys[0].removeFirst()
        view.keys = keys
        #expect(view.accessibilityElements().count == children.count - 1)
    }
}
