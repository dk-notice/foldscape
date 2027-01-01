import SwiftUI

/// The composition guides drawn over the window's picture (step 76): thin light lines with a
/// dark edge, so they read on a bright picture and a dark one, and each part a phone covers
/// dimmed, outlined and named. `PictureFrame` lays it over the picture's own view, so it
/// has the picture's size whatever the aspect lock.
///
/// It is a layer of the window, not of the render: the renderer knows nothing of it, so a
/// final image, a video, a pin's thumbnail and the control channel's `capture` never show it.
/// It takes no clicks, drags or scrolling: those go to the picture under it.
struct CompositionGuidesOverlay: View {
    let viewport: ViewportState

    var body: some View {
        // Read here, in this small view's body, so a change of guides redraws only this.
        let guides = viewport.compositionGuides.drawn(ratio: viewport.aspectLock.ratio)
        // No canvas at all while nothing is drawn: an empty one is still a layer as large as
        // the picture, blended over it on every frame.
        if !guides.isEmpty {
            Canvas { context, size in
                guard size.width > 0, size.height > 0 else { return }
                for guide in guides {
                    Self.draw(guide, in: &context, size: size)
                }
            }
            .allowsHitTesting(false)
            // Nothing to press: and computer use presses whatever element it finds at a point.
            .accessibilityHidden(true)
        }
    }

    private static func draw(_ guide: CompositionGuides.Guide, in context: inout GraphicsContext, size: CGSize) {
        for area in CompositionGuides.coveredAreas(of: guide) {
            let rect = CGRect(x: area.x * size.width, y: area.y * size.height,
                              width: area.width * size.width, height: area.height * size.height)
            // Dimmed, as the matte dims what is outside the frame.
            context.fill(Path(rect), with: .color(.black.opacity(0.3)))
            stroke(Path(rect), in: &context)
            let label = Text(area.label).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.85))
            // One line of small text with a dark copy behind it, as the lines have a dark edge.
            let at = CGPoint(x: rect.midX, y: rect.midY)
            context.draw(Text(area.label).font(.caption2.weight(.medium)).foregroundStyle(.black.opacity(0.6)),
                         at: CGPoint(x: at.x + 0.5, y: at.y + 0.5))
            context.draw(label, at: at)
        }
        var lines = Path()
        for line in CompositionGuides.lines(of: guide, ratio: size.width / size.height) {
            lines.move(to: CGPoint(x: line.fromX * size.width, y: line.fromY * size.height))
            lines.addLine(to: CGPoint(x: line.toX * size.width, y: line.toY * size.height))
        }
        stroke(lines, in: &context)
    }

    private static func stroke(_ path: Path, in context: inout GraphicsContext) {
        context.stroke(path, with: .color(.black.opacity(0.45)), lineWidth: 2)
        context.stroke(path, with: .color(.white.opacity(0.75)), lineWidth: 1)
    }
}
