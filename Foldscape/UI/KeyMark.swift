import SwiftUI

/// A key's mark on the timeline, shaped by its easing like After Effects' keys: a diamond for
/// steady, an hourglass for ease in and out (the speed pinches to nothing at the key), a circle
/// for hold.
nonisolated struct KeyMark: Shape {
    let easing: Timeline.Easing

    func path(in rect: CGRect) -> Path {
        var path = Path()
        switch easing {
        case .steady:
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
            path.closeSubpath()
        case .ease:
            // Two triangles meeting at their tips in the middle: ⧗.
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.midY))
            path.closeSubpath()
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.midY))
            path.closeSubpath()
        case .hold:
            path.addEllipse(in: rect.insetBy(dx: rect.width * 0.1, dy: rect.height * 0.1))
        }
        return path
    }
}

extension Timeline.Easing {
    /// On screen (menus, tooltips, the easing buttons).
    var name: String {
        switch self {
        case .steady: "Steady"
        case .ease: "Ease"
        case .hold: "Hold"
        }
    }

    var explanation: String {
        switch self {
        case .steady: "Steady: through the key at an even speed"
        case .ease: "Ease: slows to a stop at the key, then speeds up again"
        case .hold: "Hold: stays as this key until the next one, then jumps"
        }
    }
}
