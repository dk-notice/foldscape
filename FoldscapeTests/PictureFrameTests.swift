import AppKit
import SwiftUI
import Testing
@testable import Foldscape

/// The picture's place in the window under the aspect lock (step 74).
@Suite(.tags(.model))
@MainActor
struct PictureFrameTests {
    /// Stands in for the Metal view: counts how often SwiftUI makes it.
    private struct Stand: NSViewRepresentable {
        final class Count { var made = 0 }
        let count: Count
        func makeNSView(context: Context) -> NSView {
            count.made += 1
            let view = NSView()
            view.identifier = NSUserInterfaceItemIdentifier("picture")
            return view
        }
        func updateNSView(_ view: NSView, context: Context) {}
    }

    private static func picture(in view: NSView) -> NSView? {
        if view.identifier?.rawValue == "picture" { return view }
        return view.subviews.lazy.compactMap { picture(in: $0) }.first
    }

    /// The fault this catches: a layout that swaps views between a free and a locked picture
    /// (an `if`) makes a second `ViewportView`, and with it a second renderer that compiles its
    /// kernels again and loses the picture's progress.
    @Test func changingTheShapeResizesTheSamePictureView() throws {
        let viewport = AppState.forTests().viewport
        let count = Stand.Count()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: PictureFrame(viewport: viewport) { Stand(count: count) })
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        let first = try #require(Self.picture(in: host))
        #expect(first.frame.size == CGSize(width: 800, height: 600), "a free picture fills the room")

        var sizes: [CGSize] = []
        for (shape, portrait) in [(AspectLock.Shape.square, false), (.sixteenByNine, false), (.sixteenByNine, true), (.free, true)] {
            viewport.aspectLock.choose(shape)
            viewport.aspectLock.isPortrait = portrait
            // SwiftUI lays out again on a later turn of the main loop: wait for the new size
            // itself (every step here changes it), not for a fixed time.
            let before = try #require(Self.picture(in: host)).frame.size
            for _ in 0..<400 {
                host.layoutSubtreeIfNeeded()
                if Self.picture(in: host)?.frame.size != before { break }
                RunLoop.main.run(until: Date().addingTimeInterval(0.005))
            }
            let now = try #require(Self.picture(in: host))
            #expect(now === first, "\(viewport.aspectLock.shortName): the same view")
            sizes.append(now.frame.size)
            // Centered in the room, to within a pixel.
            let inHost = now.convert(now.bounds, to: host)
            #expect(abs(inHost.midX - 400) <= 1 && abs(inHost.midY - 300) <= 1, "\(viewport.aspectLock.shortName)")
        }
        // The guides are a layer over that same view (step 76), and a click where one is drawn
        // still lands on the picture.
        for guide in CompositionGuides.Guide.allCases { viewport.compositionGuides.set(guide, on: true) }
        for _ in 0..<20 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.005))
        }
        #expect(try #require(Self.picture(in: host)) === first, "with the guides on: the same view")
        #expect(host.hitTest(NSPoint(x: 400, y: 300)) === first, "the center cross takes no click")
        #expect(count.made == 1)
        #expect(sizes[0] == CGSize(width: 600, height: 600))
        #expect(sizes[1].width == 800 && abs(sizes[1].height - 450) <= 0.5)
        #expect(sizes[2].height == 600 && abs(sizes[2].width - 337.5) <= 0.5)
        #expect(sizes[3] == CGSize(width: 800, height: 600))
    }
}
