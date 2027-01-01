import Testing
@testable import Foldscape

/// A drag that starts while a number box is being typed in waits one turn, so the typed value is
/// its own undo step (`TypingHandoff`, used by the timeline ruler, the Curve Editor and the light ball).
@Suite(.tags(.model))
nonisolated struct TypingHandoffTests {
    @Test func startsAtOnceWhenNothingIsTyped() {
        var handoff = TypingHandoff()
        #expect(handoff.request(isTyping: false) == .start)
        #expect(!handoff.isWaiting)
    }

    @Test func waitsOnceWhileTypingThenStartsAfterRelease() {
        var handoff = TypingHandoff()
        // The first movement while typing ends the typing and schedules one release.
        #expect(handoff.request(isTyping: true) == .waitAndRelease)
        // Further movements before that turn neither start the drag nor schedule another release,
        // even once the text field has let go.
        #expect(handoff.request(isTyping: true) == .wait)
        #expect(handoff.request(isTyping: false) == .wait)
        handoff.release()
        #expect(handoff.request(isTyping: false) == .start)
    }
}
