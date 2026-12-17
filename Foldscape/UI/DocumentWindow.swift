import AppKit
import SwiftUI

/// Ties the window to the open file the Mac way (step 12c): the unsaved-changes dot in the close
/// button, the file's icon beside the title (⌘-click it for the folder, drag it to Finder or Mail),
/// and a close that goes through Quit. SwiftUI has no switch for any of these on a plain window,
/// so this reaches the `NSWindow` from an empty view placed behind the content.
struct DocumentWindow: NSViewRepresentable {
    let isEdited: Bool
    let url: URL?
    var onWindow: ((NSWindow) -> Void)?

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        let closeGuard = context.coordinator
        let onWindow = self.onWindow
        // The view joins its window after the first update, so wait a turn of the run loop.
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.isDocumentEdited = isEdited
            window.representedURL = url
            closeGuard.install(on: window)
            onWindow?(window)
        }
    }

    func makeCoordinator() -> CloseGuard { CloseGuard() }
}

/// Closing the only window quits the app, so a close (red button, ⌘W) becomes a Quit: then one place,
/// `AppDelegate.applicationShouldTerminate`, asks about running renders and unsaved changes,
/// and a Cancel there keeps the window. Quitting itself doesn't ask the window, so this can't loop.
///
/// It stands in front of SwiftUI's own window delegate and passes everything else on to it
/// (`forwardingTarget`), so SwiftUI keeps managing the window.
final class CloseGuard: NSObject, NSWindowDelegate {
    /// SwiftUI's delegate. Held strongly: `NSWindow.delegate` is weak, and once replaced
    /// nothing else may be keeping it. Unsafe-nonisolated only so the forwarding overrides below
    /// (nonisolated in NSObject) can read it; AppKit calls them on the main thread.
    nonisolated(unsafe) private var swiftUIDelegate: NSWindowDelegate?

    func install(on window: NSWindow) {
        guard window.delegate !== self else { return }
        swiftUIDelegate = window.delegate
        window.delegate = self
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // SwiftUI says no while a final render runs (`windowDismissBehavior(.disabled)`).
        if swiftUIDelegate?.windowShouldClose?(sender) == false { return false }
        NSApp.terminate(nil)
        return false  // if Quit was cancelled, the window stays; otherwise the app closes it
    }

    nonisolated override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || (swiftUIDelegate?.responds(to: selector) ?? false)
    }

    nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
        swiftUIDelegate?.responds(to: selector) == true ? swiftUIDelegate : nil
    }
}
