import AppKit
import Testing
@testable import Foldscape

/// Quit with a number half typed: the typing is ended first, so "Save changes?" sees the value.
@Suite(.tags(.model))
@MainActor
struct QuitTypingTests {
    /// A box that refuses to end its typing.
    private final class StubbornText: NSTextView {
        override func resignFirstResponder() -> Bool { false }
    }

    /// A window never shown, so never the key window, as every window is while another app is active.
    private func window(typingIn text: NSTextView) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: .titled,
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = text
        window.makeFirstResponder(text)
        return window
    }

    @Test func typingEndsInAWindowThatIsNotTheKeyOne() {
        let window = window(typingIn: NSTextView())
        defer { window.close() }
        #expect(!window.isKeyWindow && window.firstResponder is NSTextView)
        #expect(FileMenu.endsTypingUnderWay())
        #expect(!(window.firstResponder is NSTextView))
        #expect(!FileMenu.endsTypingUnderWay())  // the second time round, Quit goes on
    }

    /// Quit must go on rather than ask the same box again forever.
    @Test func aBoxThatWontLetGoDoesNotHoldUpQuit() {
        let window = window(typingIn: StubbornText())
        defer {
            window.contentView = nil
            window.close()
        }
        #expect(!FileMenu.endsTypingUnderWay())
    }
}
