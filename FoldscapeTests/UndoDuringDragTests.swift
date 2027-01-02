import AppKit
import SwiftUI
import Testing
@testable import Foldscape

/// Undo (⌘Z) with the mouse button still down on a slider, a key on the timeline's ruler, or a
/// key or handle in the Curve Editor: the undo drops the drag, and the rest of that drag changes
/// nothing, records nothing and leaves Redo alone. The next press drags again. (The same in the
/// picture and on the light ball: `UndoTests/movingOnAfterAnUndoMidDragStaysUndone`.)
///
/// The ruler and the Curve Editor are the real views in windows that are never shown, with the
/// mouse events sent to their keys views. A slider's bar can't be driven that way (a SwiftUI
/// gesture), so its test makes the calls the bar makes. Grouping as in `UndoTests`: what follows
/// the undo is outside a group on purpose, so a step recorded there stops the test (and an
/// empty group would itself clear Redo). Whole timelines and scenes are compared outside
/// `#expect`: inside it a failure prints both, some twenty thousand characters.
@Suite(.tags(.model))
@MainActor
struct UndoDuringDragTests {
    let state = AppState.forTests()
    let undoManager = UndoManager.groupedByHand()

    init() {
        state.undoManager = undoManager
    }

    /// Shape keys at 0 s and 4 s (scale 3, then 3.5 as the step the undo takes back), cursor on
    /// the second: the cursor travels with a dragged key it sits on.
    private func twoKeysAndAnEdit() {
        undoManager.asOneEvent { state.addKey() }
        state.currentTime = 4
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
                             by first: CGSize, then second: CGSize, actionName: String) async throws {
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
        #expect(secondDragUndone)
    }

    @Test func aRulerKeyDragDroppedByAnUndoMovesNothingMore() async throws {
        twoKeysAndAnEdit()
        let window = show(TimelineRuler(state: state, rows: state.keyRows, zoom: .constant(1)),
                          width: 600, height: TimelineRuler.height(rows: state.keyRows.count))
        defer { window.close() }
        await redraw()
        let view = try #require(find(RulerKeysNSView.self, in: window.contentView))
        try await undoMidDrag(on: view, left: view.left, start: {
            let place = try #require(view.keys.keys[0].firstIndex { $0.time == 4 })
            let frame = view.keys.frame(of: .init(row: 0, index: place))
            return CGPoint(x: frame.midX, y: frame.midY)
        }, by: CGSize(width: -60, height: 0), then: CGSize(width: -120, height: 0), actionName: "Move Key")
    }

    @Test func aCurveKeyDragDroppedByAnUndoMovesNothingMore() async throws {
        twoKeysAndAnEdit()
        state.timelineView.showsCurveEditor = true
        let window = show(TimelineCurveEditor(state: state, zoom: .constant(1), rulerWidth: .constant(600)),
                          width: 900, height: 240)
        defer { window.close() }
        await redraw()
        let view = try #require(find(CurveKeysNSView.self, in: window.contentView))
        try await undoMidDrag(on: view, left: view.left, start: {
            try #require(view.keys.dots.first { $0.key.time == 4 }).center
        }, by: CGSize(width: -60, height: 12), then: CGSize(width: -120, height: 30), actionName: "Edit Curve Key")
    }

    @Test func aCurveHandleDragDroppedByAnUndoMovesNothingMore() async throws {
        twoKeysAndAnEdit()
        state.timelineView.showsCurveEditor = true
        let window = show(TimelineCurveEditor(state: state, zoom: .constant(1), rulerWidth: .constant(600)),
                          width: 900, height: 240)
        defer { window.close() }
        await redraw()
        let view = try #require(find(CurveKeysNSView.self, in: window.contentView))
        try await undoMidDrag(on: view, left: view.left, start: {
            try #require(view.keys.handles.first, "the selected key shows its handle").position
        }, by: CGSize(width: -20, height: 6), then: CGSize(width: -40, height: 14), actionName: "Edit Curve Handle")
    }

    /// What a slider's bar does (`SliderBar`): it opens the step at the first movement, writes
    /// the value at each one, and closes the step when the button comes up, undo or no undo.
    @Test func aSliderDragDroppedByAnUndoChangesNothingMore() {
        func setVignette(_ vignette: Double) {
            state.set(\.post.vignette, to: vignette, actionName: "Change Vignette")
        }
        state.setScale(2.5, asOneEventIn: undoManager)
        let start = state.scene
        state.beginEditDrag()
        setVignette(0.3)
        undoManager.undo()
        #expect(state.scene.post.vignette == start.post.vignette, "the undo dropped the drag")
        #expect(state.scene.fractal.scale != 2.5, "and took back the step before it")
        let undone = state.scene

        setVignette(0.5)
        setVignette(0.7)
        // The Mix bar's drag writes the mixer, which goes another way into the document.
        var mixer = state.mixer
        mixer.amount = 0.5
        state.setMixer(mixer, actionName: "Change Mix")
        #expect(state.mixer.amount != 0.5)
        let stillUndone = state.scene == undone
        #expect(stillUndone, "moving on changes nothing")
        #expect(undoManager.canRedo)
        state.endEditDrag(actionName: "Change Vignette")
        let undoneAfterLettingGo = state.scene == undone
        #expect(undoneAfterLettingGo)
        #expect(undoManager.canRedo)
        #expect(!undoManager.canUndo)
        undoManager.redo()
        #expect(state.scene.fractal.scale == 2.5, "Redo brings the undone step back")

        // After the button came up an edit is an edit again, drag or not.
        undoManager.asOneEvent { setVignette(0.4) }
        #expect(state.scene.post.vignette == 0.4)
        state.beginEditDrag()
        setVignette(0.6)
        undoManager.asOneEvent { state.endEditDrag(actionName: "Change Vignette") }
        #expect(state.scene.post.vignette == 0.6)
        #expect(state.undoHistory.entries.map(\.actionName) == ["Initial Scene", "Change Scale", "Change Vignette", "Change Vignette"])
    }

    /// With Auto-Key off a drag between keys stages a tweak instead of writing the document. The
    /// undo drops that tweak, and the rest of the drag must not stage it again.
    @Test func aSliderDragDroppedByAnUndoStagesNoTweak() {
        twoKeysAndAnEdit()
        state.autoKey = false
        state.currentTime = 2
        func setScale(_ scale: Double) {
            var fractal = state.scene.fractal
            fractal.scale = scale
            state.set(\.fractal, to: fractal, actionName: "Change Scale")
        }
        let shown = state.scene.fractal.scale
        state.beginEditDrag()
        setScale(2.2)
        #expect(state.scene.fractal.scale == 2.2, "the tweak shows while it is dragged")
        undoManager.undo()
        let undone = state.scene.fractal.scale
        #expect(undone != 2.2 && undone != shown, "the undo dropped the tweak and took back the step before it")
        setScale(2.3)
        #expect(state.scene.fractal.scale == undone)
        state.endEditDrag(actionName: "Change Scale")
        #expect(undoManager.canRedo)
        setScale(2.4)
        #expect(state.scene.fractal.scale == 2.4, "after the button came up a tweak is staged again")
    }
}
