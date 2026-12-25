import Foundation

/// Lets a drag that starts while a number box is being typed in wait one turn of the run loop, so
/// the typed value commits as its own undo step before the drag's `beginEditDrag()` snapshots the
/// scene. Without it, ⌘Z after the drag undid the typed value too (Batch B fresh-eyes review bug).
///
/// A view keeps one in `@State` and asks it on every `onChanged` until the drag has begun:
///
///     switch handoff.request(isTyping: FileMenu.isTyping) {
///     case .start: state.beginEditDrag(); …
///     case .waitAndRelease: FileMenu.afterEditing { handoff.release() }; return
///     case .wait: return
///     }
///
/// `EditDrag` is the fuller version, for a drag that keeps no other state (`SliderBar`): it also
/// opens and closes the undo step once, and finishes a drag that ended while waiting.
/// `LightBall` waits for a second reason: its moving light is a copy of the whole lighting, and a
/// copy taken before the typed value lands would put the old value back when the drag ends.
nonisolated struct TypingHandoff: Equatable {
    enum Answer: Equatable {
        /// Nothing is being typed (or the typed value has landed): begin the drag now.
        case start
        /// Typing: end it and call `release()` on the next turn (`FileMenu.afterEditing`).
        case waitAndRelease
        /// Already waiting for that turn: ignore this movement.
        case wait
    }

    private(set) var isWaiting = false

    mutating func request(isTyping: Bool) -> Answer {
        if isWaiting { return .wait }
        guard isTyping else { return .start }
        isWaiting = true
        return .waitAndRelease
    }

    /// The typed value has committed; the next `request` may start the drag.
    mutating func release() {
        isWaiting = false
    }
}
