import Testing
@testable import Foldscape

/// One drag is one undo step, opened once and closed once (`EditDrag`, under the inspector's
/// slider bars): also when the drag starts while a number is being typed, ends during that wait,
/// is cancelled, or loses its row; and an undo mid-drag ends the drag's movements.
@Suite(.tags(.model))
nonisolated struct EditDragTests {
    @Test func aDragOpensItsUndoStepOnceAndClosesItOnce() {
        var drag = EditDrag()
        #expect(drag.moved(isTyping: false, drops: 0) == .open)
        #expect(drag.moved(isTyping: false, drops: 0) == .underway)
        // The gesture's end and the cancel signal can both arrive: only the first closes.
        #expect(drag.gestureEnded() == true)
        #expect(drag.gestureEnded() == false)
        #expect(drag.viewWentAway() == false)
        // The next drag is a step of its own.
        #expect(drag.moved(isTyping: false, drops: 0) == .open)
    }

    @Test func aDragStartedWhileTypingOpensOnlyAfterTheTypedValueLands() {
        var drag = EditDrag()
        #expect(drag.moved(isTyping: true, drops: 0) == .waitForTyping)
        // Movements during the wait neither open the step nor schedule a second wait, even once
        // the text field has let go.
        #expect(drag.moved(isTyping: true, drops: 0) == .underway)
        #expect(drag.moved(isTyping: false, drops: 0) == .underway)
        #expect(!drag.isOpen)
        #expect(drag.typingLanded(drops: 0) == .open)
        #expect(drag.isOpen)
        #expect(drag.gestureEnded() == true)
    }

    @Test func aPressReleasedDuringTheWaitStillGetsItsUndoStep() {
        var drag = EditDrag()
        #expect(drag.moved(isTyping: true, drops: 0) == .waitForTyping)
        // Released before the typed value landed: nothing is open yet, so nothing closes...
        #expect(drag.gestureEnded() == false)
        // ...and the landing opens the step and asks for it to be ended at once.
        #expect(drag.typingLanded(drops: 0) == .openThenEnd)
        #expect(drag.viewWentAway() == true)
        #expect(!drag.isOpen)
    }

    @Test func aRowThatGoesAwayClosesAnOpenStepAndCallsOffAWait() {
        var open = EditDrag()
        #expect(open.moved(isTyping: false, drops: 0) == .open)
        #expect(open.viewWentAway() == true)
        #expect(open.viewWentAway() == false)

        var waiting = EditDrag()
        #expect(waiting.moved(isTyping: true, drops: 0) == .waitForTyping)
        #expect(waiting.viewWentAway() == false)
        // The turn that was scheduled finds nothing to do, and opens nothing.
        #expect(waiting.typingLanded(drops: 0) == .calledOff)
        #expect(!waiting.isOpen)
    }

    /// Undo with the button still down drops the open step while the gesture goes on. `drops` is
    /// the app's count of such undos (`DroppedEditDrags`): once it differs from what it was when
    /// the drag began, every movement is ignored, and the gesture's end still closes once.
    @Test func aDragAnUndoDroppedMovesNothingMoreAndStillClosesOnce() {
        var drag = EditDrag()
        // An undo before the drag begins is none of its business.
        #expect(!drag.isDropped(drops: 6))
        #expect(drag.moved(isTyping: false, drops: 7) == .open)
        #expect(drag.moved(isTyping: false, drops: 7) == .underway)
        #expect(!drag.isDropped(drops: 7))
        #expect(drag.moved(isTyping: false, drops: 8) == .dropped)
        // A redo after it doesn't bring the drag back.
        #expect(drag.moved(isTyping: false, drops: 9) == .dropped)
        #expect(drag.isDropped(drops: 9))
        #expect(drag.gestureEnded() == true)
        #expect(drag.gestureEnded() == false)
        // The next drag starts from the count as it then is.
        #expect(drag.moved(isTyping: false, drops: 9) == .open)
        #expect(drag.moved(isTyping: false, drops: 9) == .underway)

        // A drag that waited for a typed number counts from when its step opens: an undo
        // during the wait had nothing of this drag to drop.
        var waited = EditDrag()
        #expect(waited.moved(isTyping: true, drops: 3) == .waitForTyping)
        #expect(waited.typingLanded(drops: 4) == .open)
        #expect(waited.moved(isTyping: false, drops: 4) == .underway)
        #expect(waited.moved(isTyping: false, drops: 5) == .dropped)
    }
}
