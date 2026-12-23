import SwiftUI

/// Interactive 5-point monotone cubic tone curve graph for `Inspector+Post.swift`.
/// Dragging vertically moves the nearest of the five horizontal anchors (Blacks, Shadows,
/// Midtones, Highlights, Whites); double-clicking resets that anchor to the diagonal identity.
struct ToneCurveGraph: View {
    let channel: ToneCurveSpline.Channel
    let tint: Color
    let onPointChange: (WritableKeyPath<ToneCurveSpline.Channel, Double>, Double) -> Void
    let onReset: () -> Void
    let onDrag: (Bool) -> Void

    @State private var activeIndex: Int?
    @State private var isDragging = false

    private static let xs: [Double] = [0.0, 0.25, 0.5, 0.75, 1.0]
    private static let padding: CGFloat = 10

    var body: some View {
        GeometryReader { proxy in
            let rect = CGRect(
                x: Self.padding,
                y: Self.padding,
                width: max(proxy.size.width - Self.padding * 2, 1),
                height: max(proxy.size.height - Self.padding * 2, 1)
            )
            ZStack {
                Canvas { context, _ in
                    // 4×4 background grid
                    var grid = Path()
                    for step in 0...4 {
                        let f = CGFloat(step) / 4.0
                        let x = rect.minX + f * rect.width
                        let y = rect.minY + f * rect.height
                        grid.move(to: CGPoint(x: x, y: rect.minY))
                        grid.addLine(to: CGPoint(x: x, y: rect.maxY))
                        grid.move(to: CGPoint(x: rect.minX, y: y))
                        grid.addLine(to: CGPoint(x: rect.maxX, y: y))
                    }
                    context.stroke(grid, with: .color(.primary.opacity(0.10)), lineWidth: 0.75)

                    // Identity diagonal
                    var diagonal = Path()
                    diagonal.move(to: CGPoint(x: rect.minX, y: rect.maxY))
                    diagonal.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
                    context.stroke(diagonal, with: .color(.primary.opacity(0.20)),
                                   style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

                    // Monotone cubic spline curve
                    var curve = Path()
                    let samples = 64
                    for i in 0...samples {
                        let x = Double(i) / Double(samples)
                        let y = channel.evaluate(x)
                        let pt = CGPoint(x: rect.minX + x * rect.width,
                                         y: rect.maxY - y * rect.height)
                        if i == 0 { curve.move(to: pt) } else { curve.addLine(to: pt) }
                    }
                    context.stroke(curve, with: .color(tint),
                                   style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))

                    // Five anchor handles
                    let ys = channel.points
                    for i in 0..<5 {
                        let cx = rect.minX + Self.xs[i] * rect.width
                        let cy = rect.maxY - ys[i] * rect.height
                        let isActive = activeIndex == i
                        let r: CGFloat = isActive ? 5.0 : 3.75
                        let dot = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                        context.fill(Path(ellipseIn: dot), with: .color(isActive ? tint : Color(nsColor: .controlBackgroundColor)))
                        context.stroke(Path(ellipseIn: dot), with: .color(tint), lineWidth: 1.5)
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 6).fill(.primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.primary.opacity(0.14), lineWidth: 0.75))
            .contentShape(Rectangle())
            .gesture(
                TapGesture(count: 2)
                    .onEnded {
                        FileMenu.afterEditing {
                            onReset()
                        }
                    }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { drag in
                        if !isDragging {
                            FileMenu.endTyping()
                            isDragging = true
                            activeIndex = nearestAnchor(for: drag.startLocation, in: rect)
                            onDrag(true)
                        }
                        if let index = activeIndex {
                            update(index: index, location: drag.location, in: rect)
                        }
                    }
                    .onEnded { _ in
                        if isDragging {
                            isDragging = false
                            activeIndex = nil
                            onDrag(false)
                        }
                    }
            )
        }
        .frame(height: 112)
        .onDisappear {
            if isDragging {
                isDragging = false
                activeIndex = nil
                onDrag(false)
            }
        }
    }

    private func nearestAnchor(for point: CGPoint, in rect: CGRect) -> Int {
        let fx = ((point.x - rect.minX) / rect.width).clamped(to: 0...1)
        return Int((fx * 4.0).rounded()).clamped(to: 0...4)
    }

    private func update(index: Int, location: CGPoint, in rect: CGRect) {
        let fy = (1.0 - (location.y - rect.minY) / rect.height).clamped(to: 0...1)
        let path: WritableKeyPath<ToneCurveSpline.Channel, Double>
        switch index {
        case 0: path = \.blacks
        case 1: path = \.shadows
        case 2: path = \.midtones
        case 3: path = \.highlights
        default: path = \.whites
        }
        onPointChange(path, fy)
    }
}
