import AppKit
import SwiftUI
import Testing
@testable import Foldscape

/// Undo (⌘Z) with the mouse button still down on a key of the timeline's ruler, or on a key or
/// a handle in the Curve Editor: the undo drops the drag, and the rest of that drag changes
/// nothing, records nothing and leaves Redo alone. The next press drags again. Only that drag
/// is ignored: an edit from anywhere else lands as usual, during it and after. (The same in the
/// picture and on the light ball: `UndoTests/movingOnAfterAnUndoMidDragStaysUndone`.)
///
/// The ruler and the Curve Editor are the real views in windows that are never shown, with the
/// mouse events sent to their keys views. A slider's bar, a number tile and the color wheel are
/// SwiftUI gestures, which can't be driven that way (tried: events sent to the window or to
/// the hosting view reach no gesture): their rule is `EditDrag`'s (`EditDragTests`), and here is
/// only what they lean on, the count of dropped drags and a color popover showing the scene's
/// color again. Grouping as in `UndoTests`. Whole timelines are compared outside `#expect`:
/// inside it a failure prints both, some twenty thousand characters.
@Suite(.tags(.model))
@MainActor
struct UndoDuringDragTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    /// Shape keys at 0 s and 4 s (scale 3, then 3.5 as the step the undo takes back), cursor on
    /// the second: the cursor travels with a dragged key it sits on. `cameraKey`: a Camera key
    /// at 4 s too, further out.
    private func twoKeysAndAnEdit(cameraKey: Bool = false) {
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
        if cameraKey { undoManager.asOneEvent { state.scene.camera.distance = 10 } }
        state.setScale(3, asOneEventIn: undoManager)
        state.setScale(3.5, asOneEventIn: undoManager)
    }

    private func show(_ view: some View, width: CGFloat, height: CGFloat) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view.frame(width: width, height: height))
        window.contentView?.layoutSubtreeIfNeeded()
        return window
    }

    private func find<Found: NSView>(_ type: Found.Type, in view: NSView?) -> Found? {
        guard let view else { return nil }
        if let found = view as? Found { return found }
        for subview in view.subviews {
            if let found = find(type, in: subview) { return found }
        }
        return nil
    }

    /// Lets SwiftUI bring the views up to date, as it does between two mouse events.
    private func redraw() async {
        for _ in 0..<3 {
            await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        }
    }

    /// A mouse event at a point of the strip, moved `by` (right and down positive, as drawn).
    private func mouse(_ type: NSEvent.EventType, at strip: CGPoint, by: CGSize = .zero, left: CGFloat, in view: NSView) throws -> NSEvent {
        let point = CGPoint(x: strip.x - left + by.width, y: strip.y + by.height)
        return try #require(NSEvent.mouseEvent(with: type, location: view.convert(point, to: nil), modifierFlags: [], timestamp: 0,
                                               windowNumber: view.window?.windowNumber ?? 0, context: nil, eventNumber: 0,
                                               clickCount: 1, pressure: 1))
    }

    /// Press at `start`, drag, Undo, drag on, let go: after the undo nothing changes and Redo
    /// stays. `start` is asked again for the second drag, which must work as any drag does.
    private func undoMidDrag(on view: NSView, left: @autoclosure () -> CGFloat, start: () throws -> CGPoint,
                             by first: CGSize, then second: CGSize, actionName: String,
                             secondDragIsUndoneWhole: Bool = true) async throws {
        var at = try start()
        view.mouseDown(with: try mouse(.leftMouseDown, at: at, left: left(), in: view))
        view.mouseDragged(with: try mouse(.leftMouseDragged, at: at, by: first, left: left(), in: view))
        let dragged = state.timeline
        #expect(state.isEditingDrag, "the drag is open")

        undoManager.undo()
        let undone = state.timeline, cursor = state.currentTime
        let undoDroppedTheDrag = undone != dragged
        #expect(undoDroppedTheDrag, "the undo dropped the drag")
        // Read from the key, not at the cursor: the cursor went with the key and stays there.
        #expect(state.timeline.sceneAtKey(1).fractal.scale == 3, "and took back the step before it")
        await redraw()

        view.mouseDragged(with: try mouse(.leftMouseDragged, at: at, by: second, left: left(), in: view))
        let stillUndone = state.timeline == undone
        #expect(stillUndone, "moving on changes nothing")
        #expect(state.currentTime == cursor)
        #expect(undoManager.canRedo)
        view.mouseUp(with: try mouse(.leftMouseUp, at: at, by: second, left: left(), in: view))
        let undoneAfterLettingGo = state.timeline == undone
        #expect(undoneAfterLettingGo, "nor does letting go")
        #expect(undoManager.canRedo)
        #expect(undoManager.undoActionName == "Change Scale")
        undoManager.redo()
        #expect(state.timeline.sceneAtKey(1).fractal.scale == 3.5, "Redo brings the undone step back")

        // The next press drags again, as one undo step.
        await redraw()
        at = try start()
        let before = state.timeline
        view.mouseDown(with: try mouse(.leftMouseDown, at: at, left: left(), in: view))
        view.mouseDragged(with: try mouse(.leftMouseDragged, at: at, by: first, left: left(), in: view))
        let letGoAgain = try mouse(.leftMouseUp, at: at, by: first, left: left(), in: view)
        undoManager.asOneEvent { view.mouseUp(with: letGoAgain) }
        let secondDragMoved = state.timeline != before
        #expect(secondDragMoved)
        #expect(undoManager.undoActionName == actionName)
        undoManager.undo()
        let secondDragUndone = state.timeline == before
        #expect(secondDragUndone == secondDragIsUndoneWhole)
    }

    private func rulerWindow() -> NSWindow {
        show(TimelineRuler(state: state, rows: state.keyRows, zoom: .constant(1)),
             width: 600, height: TimelineRuler.height(rows: state.keyRows.count))
    }

    private func curveEditorWindow() -> NSWindow {
        state.timelineView.showsCurveEditor = true
        return show(TimelineCurveEditor(state: state, zoom: .constant(1), rulerWidth: .constant(600)),
                    width: 900, height: 240)
    }

    /// The middle of the All keys row's key at 4 s, in the strip's points.
    private func keyAtFourSeconds(_ view: RulerKeysNSView) throws -> CGPoint {
        let place = try #require(view.keys.keys[0].firstIndex { $0.time == 4 })
        let frame = view.keys.frame(of: .init(row: 0, index: place))
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    @Test func aRulerKeyDragDroppedByAnUndoMovesNothingMore() async throws {
        twoKeysAndAnEdit()
        let window = rulerWindow()
        defer { window.close() }
        await redraw()
        let view = try #require(find(RulerKeysNSView.self, in: window.contentView))
        try await undoMidDrag(on: view, left: view.left, start: { try keyAtFourSeconds(view) },
                              by: CGSize(width: -60, height: 0), then: CGSize(width: -120, height: 0), actionName: "Move Key")
    }

    @Test func aCurveKeyDragDroppedByAnUndoMovesNothingMore() async throws {
        twoKeysAndAnEdit()
        let window = curveEditorWindow()
        defer { window.close() }
        await redraw()
        let view = try #require(find(CurveKeysNSView.self, in: window.contentView))
        try await undoMidDrag(on: view, left: view.left, start: {
            try #require(view.keys.dots.first { $0.key.time == 4 }).center
        }, by: CGSize(width: -60, height: 12), then: CGSize(width: -120, height: 30), actionName: "Edit Curve Key")
    }

    /// A Camera key's value is written straight to the key, past undo (cameras aren't undone):
    /// the rest of a dropped drag must not write it either. The undo leaves the key the
    /// distance the drag gave it; what is checked is that moving on changes it no more.
    @Test func aCameraCurveKeyDragDroppedByAnUndoMovesNothingMore() async throws {
        twoKeysAndAnEdit(cameraKey: true)
        state.timelineView.selectedCurveParameterID = "camera.distance"
        let window = curveEditorWindow()
        defer { window.close() }
        await redraw()
        let view = try #require(find(CurveKeysNSView.self, in: window.contentView))
        #expect(state.activeCurveParameter.track == .camera)
        try await undoMidDrag(on: view, left: view.left, start: {
            try #require(view.keys.dots.first { $0.key.time == 4 }).center
        }, by: CGSize(width: -60, height: 12), then: CGSize(width: -120, height: 40), actionName: "Edit Curve Key",
                              secondDragIsUndoneWhole: false)
    }

    @Test func aCurveHandleDragDroppedByAnUndoMovesNothingMore() async throws {
        twoKeysAndAnEdit()
        let window = curveEditorWindow()
        defer { window.close() }
        await redraw()
        let view = try #require(find(CurveKeysNSView.self, in: window.contentView))
        try await undoMidDrag(on: view, left: view.left, start: {
            try #require(view.keys.handles.first, "the selected key shows its handle").position
        }, by: CGSize(width: -20, height: 6), then: CGSize(width: -40, height: 14), actionName: "Edit Curve Handle")
    }

    /// Only the dropped drag is ignored. With its button still down, a key added by its
    /// shortcut, an edit through the control channel and a file opened all land, each with its
    /// undo step, and so does an edit after the button came up.
    @Test func otherEditsLandDuringAndAfterADroppedDrag() async throws {
        twoKeysAndAnEdit()
        let window = rulerWindow()
        defer { window.close() }
        await redraw()
        let view = try #require(find(RulerKeysNSView.self, in: window.contentView))
        let at = try keyAtFourSeconds(view)
        view.mouseDown(with: try mouse(.leftMouseDown, at: at, left: view.left, in: view))
        view.mouseDragged(with: try mouse(.leftMouseDragged, at: at, by: CGSize(width: -60, height: 0), left: view.left, in: view))
        undoManager.undo()
        await redraw()

        state.currentTime = 2
        undoManager.asOneEvent { state.addKey() }
        #expect(state.timeline.moments.map(\.time) == [0, 2, 4])
        #expect(undoManager.undoActionName == "Add Key")

        let reply = await state.respondToControl("key ease shape@4 ease")
        #expect(!reply.hasPrefix("error"), "\(reply)")
        #expect(state.timeline.track(.shape).keys.last?.easing == .ease)
        #expect(undoManager.undoActionName != "Add Key", "the control channel's edit is a step of its own")

        var opened = state.scene
        opened.fractal.scale = 2.2
        let url = URL(filePath: "/nowhere/Opened.foldscape")
        undoManager.asOneEvent { state.load(opened, from: url, actionName: "Open Scene") }
        #expect(state.scene.fractal.scale == 2.2)
        #expect(state.fileURL == url)
        #expect(undoManager.undoActionName == "Open Scene")

        // The drag itself stays dropped: its later movements and its end change nothing.
        let before = state.timeline, cursor = state.currentTime
        view.mouseDragged(with: try mouse(.leftMouseDragged, at: at, by: CGSize(width: -120, height: 0), left: view.left, in: view))
        view.mouseUp(with: try mouse(.leftMouseUp, at: at, by: CGSize(width: -120, height: 0), left: view.left, in: view))
        let unmoved = state.timeline == before
        #expect(unmoved)
        #expect(state.currentTime == cursor)
        #expect(undoManager.undoActionName == "Open Scene")

        // After the button came up.
        state.setScale(2.6, asOneEventIn: undoManager)
        #expect(state.scene.fractal.scale == 2.6)
        #expect(undoManager.undoActionName == "Change Scale")
        undoManager.undo()
        #expect(state.scene.fractal.scale == 2.2)
        undoManager.undo()
        #expect(state.fileURL == nil, "undoing the Open takes the file back with the scene")
    }

    /// A mouse-up can be lost to an alert or another app. The ruler's key drag then ends when
    /// its window loses the keyboard, so its undo step isn't left open over the edits that
    /// follow, and an undo after it finds nothing of the drag to drop or to ignore.
    @Test func aRulerKeyDragWhoseMouseUpIsLostEndsWhenTheWindowLosesTheKeyboard() async throws {
        twoKeysAndAnEdit()
        let window = rulerWindow()
        defer { window.close() }
        await redraw()
        let view = try #require(find(RulerKeysNSView.self, in: window.contentView))
        let at = try keyAtFourSeconds(view)
        view.mouseDown(with: try mouse(.leftMouseDown, at: at, left: view.left, in: view))
        view.mouseDragged(with: try mouse(.leftMouseDragged, at: at, by: CGSize(width: -60, height: 0), left: view.left, in: view))
        #expect(state.isEditingDrag)

        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
        await redraw()
        #expect(!state.isEditingDrag, "the drag ended without its mouse-up")
        #expect(undoManager.undoActionName == "Move Key", "as one step")

        undoManager.undo()
        #expect(state.timeline.moments.map(\.time) == [0, 4])
        state.currentTime = 4
        state.setScale(3.2, asOneEventIn: undoManager)
        #expect(state.timeline.sceneAtKey(1).fractal.scale == 3.2, "an edit after it lands")
        #expect(undoManager.undoActionName == "Change Scale", "with its own undo step")

        // The lost press's late movements are nobody's.
        let before = state.timeline
        view.mouseDragged(with: try mouse(.leftMouseDragged, at: at, by: CGSize(width: -120, height: 0), left: view.left, in: view))
        view.mouseUp(with: try mouse(.leftMouseUp, at: at, by: CGSize(width: -120, height: 0), left: view.left, in: view))
        let unmoved = state.timeline == before
        #expect(unmoved)
        #expect(undoManager.undoActionName == "Change Scale")
    }

    // MARK: What the bars, the tiles and the color wheel lean on

    /// A value drag is over once `DroppedEditDrags.count` differs from what it was at its
    /// start (`EditDrag.moved`): an undo, a redo and a jump in the Undo History each count, with
    /// or without an open step, and an edit doesn't.
    @Test func anUndoARedoAndAHistoryJumpEachDropTheDragsUnderWay() {
        state.setScale(2.5, asOneEventIn: undoManager)
        var count = DroppedEditDrags.count
        func counted() -> Bool {
            defer { count = DroppedEditDrags.count }
            return DroppedEditDrags.count > count
        }
        state.setScale(2.6, asOneEventIn: undoManager)
        state.beginEditDrag()
        state.set(\.post.vignette, to: 0.3, actionName: "Change Vignette")
        #expect(!counted(), "an edit and a drag's own movements drop nothing")
        undoManager.undo()
        #expect(counted(), "an undo, with a drag's step open")
        #expect(!state.isEditingDrag)
        undoManager.undo()
        #expect(counted(), "an undo, with none open")
        undoManager.redo()
        #expect(counted(), "a redo")
        state.jumpToUndoHistory(index: 0)
        #expect(counted(), "a history jump")
    }

    /// The color popover keeps the color as hue, saturation and brightness of its own, which the
    /// wheel writes. When an undo drops the wheel's drag the wheel writes no more (`EditDrag`),
    /// and the popover must take the scene's color back: left on the undone one, its boxes
    /// showed it and the next Brightness change wrote that hue into the scene.
    @Test func aColorPopoverGoesBackToTheScenesColorAfterAnUndo() async throws {
        let register = ControlRegister()
        state.controlRegister = register
        let orange = SIMD3<Double>(0.8, 0.3, 0.05)
        undoManager.asOneEvent { state.set(\.lighting.sunColour, to: orange, actionName: "Change Sun Color") }
        let window = show(SunColourEditor(state: state).environment(\.controlRegister, register)
            .environment(\.controlSection, "Sun Color"), width: 260, height: 380)
        defer { window.close() }
        await waitByYielding(atMost: 10) { (try? register.find("Sun Color/Hue")) != nil }

        #expect(await state.respondToControl("set Sun Color/Hue = 120").hasPrefix("ok"))
        #expect(abs(HSBColour(linear: state.scene.lighting.sunColour).hue - 1.0 / 3) < 0.01, "green, as the wheel would make it")
        undoManager.undo()
        #expect(state.scene.lighting.sunColour == orange)
        await AppState.viewsUpdated()

        #expect(await state.respondToControl("set Sun Color/Brightness = 50").hasPrefix("ok"))
        let written = HSBColour(linear: state.scene.lighting.sunColour)
        #expect(abs(written.hue - HSBColour(linear: orange).hue) < 0.01, "the scene's hue, not the undone green")
        #expect(abs(written.brightness - 0.5) < 0.01)
    }

    /// The sun's color editor as the Light tab shows it, bound to the scene.
    private struct SunColourEditor: View {
        let state: AppState

        var body: some View {
            ColourEditorPopover(label: "Sun Color", colour: state.scene.lighting.sunColour,
                                set: { state.set(\.lighting.sunColour, to: $0, actionName: "Change Sun Color") },
                                onDrag: { $0 ? state.beginEditDrag() : state.endEditDrag(actionName: "Change Sun Color") },
                                close: {})
        }
    }
}
