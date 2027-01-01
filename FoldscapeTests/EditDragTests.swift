import Testing
@testable import Foldscape

/// One drag is one undo step, opened once and closed once (`EditDrag`, under the inspector's
/// slider bars): also when the drag starts while a number is being typed, ends during that wait,
/// is cancelled, or loses its row.
@Suite(.tags(.model))
nonisolated struct EditDragTests {
    @Test func aDragOpensItsUndoStepOnceAndClosesItOnce() {
        var drag = EditDrag()
        #expect(drag.moved(isTyping: false) == .open)
        #expect(drag.moved(isTyping: false) == .underway)
        // The gesture's end and the cancel signal can both arrive: only the first closes.
        #expect(drag.gestureEnded() == true)
        #expect(drag.gestureEnded() == false)
        #expect(drag.viewWentAway() == false)
        // The next drag is a step of its own.
        #expect(drag.moved(isTyping: false) == .open)
    }

    @Test func aDragStartedWhileTypingOpensOnlyAfterTheTypedValueLands() {
        var drag = EditDrag()
        #expect(drag.moved(isTyping: true) == .waitForTyping)
        // Movements during the wait neither open the step nor schedule a second wait, even once
        // the text field has let go.
        #expect(drag.moved(isTyping: true) == .underway)
        #expect(drag.moved(isTyping: false) == .underway)
        #expect(!drag.isOpen)
        #expect(drag.typingLanded() == .open)
        #expect(drag.isOpen)
        #expect(drag.gestureEnded() == true)
    }

    @Test func aPressReleasedDuringTheWaitStillGetsItsUndoStep() {
        var drag = EditDrag()
        #expect(drag.moved(isTyping: true) == .waitForTyping)
        // Released before the typed value landed: nothing is open yet, so nothing closes...
        #expect(drag.gestureEnded() == false)
        // ...and the landing opens the step and asks for it to be ended at once.
        #expect(drag.typingLanded() == .openThenEnd)
        #expect(drag.viewWentAway() == true)
        #expect(!drag.isOpen)
    }

    @Test func aRowThatGoesAwayClosesAnOpenStepAndCallsOffAWait() {
        var open = EditDrag()
        #expect(open.moved(isTyping: false) == .open)
        #expect(open.viewWentAway() == true)
        #expect(open.viewWentAway() == false)

        var waiting = EditDrag()
        #expect(waiting.moved(isTyping: true) == .waitForTyping)
        #expect(waiting.viewWentAway() == false)
        // The turn that was scheduled finds nothing to do, and opens nothing.
        #expect(waiting.typingLanded() == .calledOff)
        #expect(!waiting.isOpen)
    }
}
