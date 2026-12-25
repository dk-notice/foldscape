import Foundation

/// The rule every value drag keeps: one drag is one undo step, opened once and closed once,
/// whatever happens to the gesture on the way. A view keeps one (out of SwiftUI's sight, so
/// nothing redraws at mouse rate) and asks it at each of the four moments below; `EditDrag`
/// answers what to do and the view does it (`AppState.beginEditDrag()` / `endEditDrag`, usually
/// through an `onDrag(Bool)` closure).
///
/// What it guards against, each a bug this project has had:
/// - A drag that starts while a number box is being typed in must wait one turn of the run loop,
///   so the typed value lands as its own undo step before the drag's step opens. Otherwise ⌘Z
///   after the drag undid the typed value too (Batch B fresh-eyes review).
/// - A drag that ends during that one-turn wait still opens and closes its step, so the click's
///   value isn't lost.
/// - SwiftUI can cancel a gesture without `onEnded` (an app switch, an alert), and a row can go
///   away mid-drag (its tab switched by a shortcut, its section closed). Either must close the
///   step; neither may close it twice.
///
/// The three hooks a view needs: `@GestureState` set while the gesture is live, whose reset
/// reports a cancelled drag (`gestureEnded()`); `onEnded` (`gestureEnded()` too); and
/// `onDisappear` (`viewWentAway()`).
///
/// `SliderBar` is built on it. `TypingHandoff` is the wait alone, for the drags that keep their
/// own state for the rest (the timeline ruler, the Curve Editor, the light ball).
nonisolated struct EditDrag: Equatable {
    /// What a movement of the pointer should do.
    enum Movement: Equatable {
        /// Open the undo step now, then apply the movement.
        case open
        /// A number is being typed: end the typing and call `typingLanded()` on the next turn
        /// (`FileMenu.afterEditing`). The undo step isn't open yet.
        case waitForTyping
        /// The step is open, or the wait is on: nothing to open.
        case underway
    }

    /// What to do once the typed value has landed.
    enum AfterTyping: Equatable {
        /// The view went away while waiting: do nothing.
        case calledOff
        /// Open the undo step; the drag goes on.
        case open
        /// Open the undo step, apply the value, and end the drag (`viewWentAway()` or
        /// `gestureEnded()` then closes it): the pointer was released during the wait.
        case openThenEnd
    }

    /// True while the undo step is open.
    private(set) var isOpen = false
    /// True during the one-turn wait for a typed value to land.
    private(set) var isWaitingForTyping = false
    private var endedWhileWaiting = false

    /// The pointer moved. Ask on every movement: only the first one opens anything.
    mutating func moved(isTyping: Bool) -> Movement {
        if isOpen || isWaitingForTyping { return .underway }
        guard isTyping else {
            isOpen = true
            return .open
        }
        isWaitingForTyping = true
        endedWhileWaiting = false
        return .waitForTyping
    }

    /// The turn after `waitForTyping`: the typed value is in the scene.
    mutating func typingLanded() -> AfterTyping {
        guard isWaitingForTyping else { return .calledOff }
        isWaitingForTyping = false
        isOpen = true
        guard endedWhileWaiting else { return .open }
        endedWhileWaiting = false
        return .openThenEnd
    }

    /// The gesture ended or was cancelled. True: close the undo step now. During the wait it
    /// answers false and `typingLanded()` answers `openThenEnd` instead.
    mutating func gestureEnded() -> Bool {
        if isWaitingForTyping {
            endedWhileWaiting = true
            return false
        }
        return close()
    }

    /// The view went away (or the drag must stop for another reason): calls off a wait. True:
    /// close the undo step now.
    mutating func viewWentAway() -> Bool {
        isWaitingForTyping = false
        endedWhileWaiting = false
        return close()
    }

    private mutating func close() -> Bool {
        guard isOpen else { return false }
        isOpen = false
        return true
    }
}
