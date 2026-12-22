/// The slider or wheel drag a popover started and hasn't ended, so that closing the popover ends
/// that drag and no other. A popover closes on the press outside it, which may already have begun
/// a drag elsewhere (an inspector slider), and `AppState.endEditDrag` ends whichever drag is open.
@MainActor
final class OwnDrag {
    private var end: (() -> Void)?

    /// `onDrag`, remembering its start here. An end without a start of its own is dropped: it
    /// comes from a slider that reports late, after the popover closed.
    func tracking(_ onDrag: @escaping (Bool) -> Void) -> (Bool) -> Void {
        { [self] began in
            if began {
                end = { onDrag(false) }
                onDrag(true)
            } else {
                endIfOpen()
            }
        }
    }

    func endIfOpen() {
        let end = end
        self.end = nil
        end?()
    }
}
