import AppKit

/// A menu item that runs a closure: for a menu built in AppKit at the moment it is asked for
/// (a ruler key's right-click menu), where SwiftUI's `Button` and `Toggle` aren't at hand.
/// `nonisolated` because `NSMenuItem`'s own initializers are; the closure still runs on the
/// main actor, where AppKit sends a menu's action.
nonisolated final class ActionMenuItem: NSMenuItem {
    private let run: @MainActor () -> Void

    /// `isOn` gives it a checkmark.
    init(_ title: String, isOn: Bool = false, isEnabled: Bool = true, run: @escaping @MainActor () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(chosen), keyEquivalent: "")
        target = self
        state = isOn ? .on : .off
        self.isEnabled = isEnabled
    }

    required init(coder: NSCoder) { fatalError("Not used from a nib") }

    @objc @MainActor private func chosen() { run() }
}
