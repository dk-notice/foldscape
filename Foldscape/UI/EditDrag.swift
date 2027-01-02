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
/// - An undo (⌘Z) with the button still down drops the open step, and the gesture goes on. The
///   rest of it must move nothing (`Movement.dropped`): each later movement was an edit of its
///   own from the undone scene, an undo step apiece, and cleared Redo (fixed 2027-01-01). The
///   view passes `DroppedEditDrags.count` at every movement, and a drag whose count has changed
///   since it began has been dropped.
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
        /// An undo dropped this drag: ignore the movement, and every one until the gesture ends
        /// (`gestureEnded()` still answers true once, and closing a step that is gone is harmless).
        case dropped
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
    /// `DroppedEditDrags.count` when this drag's undo step opened.
    private var dropsAtStart = 0

    /// The pointer moved. Ask on every movement: only the first one opens anything. `drops` is
    /// `DroppedEditDrags.count` now.
    mutating func moved(isTyping: Bool, drops: Int) -> Movement {
        if isDropped(drops: drops) { return .dropped }
        if isOpen || isWaitingForTyping { return .underway }
        dropsAtStart = drops
        guard isTyping else {
            isOpen = true
            return .open
        }
        isWaitingForTyping = true
        endedWhileWaiting = false
        return .waitForTyping
    }

    /// True once an undo has dropped this drag, until the gesture ends: for what a view would
    /// do at the release (the gradient ramp's tear-off removes a stop).
    func isDropped(drops: Int) -> Bool {
        isOpen && drops != dropsAtStart
    }

    /// The turn after `waitForTyping`: the typed value is in the scene. `drops` is
    /// `DroppedEditDrags.count` now: the step opens here, so the drag counts from here. An
    /// undo during the wait had no step of this drag to drop and must not end it.
    mutating func typingLanded(drops: Int) -> AfterTyping {
        guard isWaitingForTyping else { return .calledOff }
        isWaitingForTyping = false
        isOpen = true
        dropsAtStart = drops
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

/// How many times an undo, a redo or a history jump has dropped the drags under way
/// (`AppState.discardActiveEditDrag`). A value drag notes it when it begins and is over once it
/// differs (`EditDrag.moved`; the ruler's and the Curve Editor's key drags compare it
/// themselves), as the picture's drags do with `AppState.pictureDragDiscards`.
///
/// One count for the app, not one per window: a slider bar is handed a value and an `onDrag`
/// through its row or a color popover and never sees the `AppState` whose undo dropped it. One
/// mouse drags one thing at a time, and a drag only asks whether the count has changed.
@MainActor enum DroppedEditDrags {
    private(set) static var count = 0

    static func oneMore() { count += 1 }
}
