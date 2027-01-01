import AppKit
import SwiftUI

/// Seconds ↔ points across a strip of time `width` points wide that shows a clip `length`
/// seconds long: the Timeline's ruler and the Curve Editor's graph both draw on one.
struct TimeScale: Equatable {
    let width: CGFloat
    let length: Double

    /// How near, in points, a dragged cursor or key must come to a target to snap to it.
    static let snapDistance: CGFloat = 6

    var pointsPerSecond: CGFloat { max(1, width - 2 * TimelineRuler.inset) / length }
    func x(_ time: Double) -> CGFloat { TimelineRuler.inset + time * pointsPerSecond }
    func time(_ x: CGFloat) -> Double { ((x - TimelineRuler.inset) / pointsPerSecond).clamped(to: 0...length) }

    /// Seconds between labelled ticks: the smallest of 0.02, 0.05, 0.1, 0.25, 0.5, 1, 2, 5,
    /// 10 … that leaves at least 44 points between labels.
    var labelStep: Double {
        let steps = [0.02, 0.05, 0.1, 0.25, 0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 1800]
        return steps.first { $0 * pointsPerSecond >= 44 } ?? 3600
    }

    /// The band of seconds: a tick and a label at each `labelStep`, and shorter, fainter ticks
    /// between, for the part from `left` that is `width` points wide. `atLabel` is called with
    /// each labelled tick's x after it is drawn (the Curve Editor's gridlines).
    func drawTicks(in context: GraphicsContext, from left: CGFloat, width: CGFloat,
                   atLabel: (CGFloat) -> Void = { _ in }) {
        let step = labelStep
        let minor = step / (step >= 1 && step.truncatingRemainder(dividingBy: 5) == 0 ? 5 : 2)
        let first = max(0, Int((time(left) / minor).rounded(.down)) - 1)
        let last = time(left + width)
        var index = first
        var time = Double(index) * minor
        while time <= last + 1e-9 {
            let x = x(time)
            let isLabel = abs((time / step).rounded() * step - time) < 1e-6
            var line = Path()
            line.move(to: CGPoint(x: x, y: isLabel ? 14 : 17))
            line.addLine(to: CGPoint(x: x, y: TimelineRuler.rulerHeight))
            context.stroke(line, with: .color(.secondary.opacity(isLabel ? 0.8 : 0.4)), lineWidth: 1)
            if isLabel {
                context.draw(Text(TimelineRuler.label(time)).font(.system(size: 9)).foregroundStyle(.secondary),
                             at: CGPoint(x: x, y: 6), anchor: time == 0 ? .leading : .center)
                atLabel(x)
            }
            index += 1
            time = Double(index) * minor
        }
    }

    /// The target nearest `time` when it is within `snapDistance` points; nil when none is, and
    /// always with Option held (to place freely).
    func snapTarget(for time: Double, among targets: [Double]) -> Double? {
        guard !NSEvent.modifierFlags.contains(.option),
              let nearest = targets.min(by: { abs($0 - time) < abs($1 - time) }),
              abs(nearest - time) * pointsPerSecond <= Self.snapDistance else { return nil }
        return nearest
    }
}

/// The zoomed strip of time the Timeline's ruler and the Curve Editor's graph are drawn in: it
/// scrolls sideways, zooms with a pinch, keeps the cursor in view and follows it while playing.
/// `content` is laid out from the top left on the whole clip's width and is given the scale,
/// where the strip is scrolled to, and how many points of it show.
struct TimeScroll<Content: View>: View {
    let state: AppState
    /// How many times the visible width the whole clip is drawn: 1 shows it all. Kept by the
    /// strip, whose −, + and Fit buttons change it; a pinch here does too. A viewing choice, not
    /// saved; local view state rather than `AppState`, since a pinch changes it at gesture rate.
    @Binding var zoom: CGFloat
    let height: CGFloat
    /// Whether a key or handle is being dragged, asked when the cursor moves.
    let isDragging: () -> Bool
    @ViewBuilder let content: (_ scale: TimeScale, _ scrollX: CGFloat, _ visible: CGFloat) -> Content

    /// Where the zoomed strip is scrolled to, and its offset as last reported.
    @State private var scrollPosition = ScrollPosition(edge: .leading)
    @State private var scrollX: CGFloat = 0
    /// The zoom when the pinch began, and the point it is centred on (from the strip's left
    /// edge as seen); nil between pinches.
    @State private var pinch: (zoom: CGFloat, anchor: CGFloat)?
    /// Goes back to false when the pinch ends or macOS cancels it (an app switch, an alert),
    /// which `onEnded` doesn't report: `pinch` left set would anchor the zoom buttons, and
    /// start the next pinch, at the old one's point.
    @GestureState private var pinchIsLive = false

    var body: some View {
        GeometryReader { geometry in
            let visible = geometry.size.width
            let scale = TimeScale(width: visible * TimelineRuler.clamped(zoom, width: visible, length: state.timeline.length),
                                  length: state.timeline.length)
            ScrollView(.horizontal) {
                ZStack(alignment: .topLeading) {
                    content(scale, scrollX, visible)
                }
                .frame(width: scale.width, height: height, alignment: .topLeading)
                .simultaneousGesture(pinch(visible: visible))
            }
            .scrollPosition($scrollPosition)
            .scrollIndicators(scale.width > visible ? .automatic : .never)
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.x }) { _, x in scrollX = x }
            .onChange(of: scale.width) { old, new in
                rescroll(fromWidth: old, toWidth: new, visible: visible)
            }
            .onChange(of: state.currentTime) { _, time in
                keepInView(scale.x(time), visible: visible)
            }
            .onChange(of: pinchIsLive) { _, live in
                if !live { pinch = nil }
            }
            .task(id: Follow(isPlaying: state.isPlaying, width: scale.width, visible: visible)) {
                await followWhilePlaying(scale, visible: visible)
            }
        }
    }

    /// After a zoom: the pinch's point stays put; for a button, the cursor if it is in view, else
    /// the middle.
    private func rescroll(fromWidth old: CGFloat, toWidth new: CGFloat, visible: CGFloat) {
        let cursor = TimeScale(width: old, length: state.timeline.length).x(state.time(at: .now)) - scrollX
        let anchor = pinch?.anchor ?? ((0...visible).contains(cursor) ? cursor : visible / 2)
        scrollPosition.scrollTo(x: TimelineRuler.offset(keeping: anchor, at: scrollX, from: old, to: new, visible: visible))
    }

    /// A cursor moved out of view (Next Key, a typed time) brings the strip with it; not while a
    /// key is dragged, which would jump the strip away from under the mouse.
    private func keepInView(_ x: CGFloat, visible: CGFloat) {
        guard !isDragging(), x < scrollX || x > scrollX + visible else { return }
        scrollPosition.scrollTo(x: max(0, x - visible / 2))
    }

    /// What the playing cursor's follower depends on, so it starts again when any changes.
    private struct Follow: Hashable {
        let isPlaying: Bool
        let width, visible: CGFloat
    }

    /// While playing, a cursor that leaves the view turns the page, so it starts again near the
    /// left. Checked four times a second and scrolled only then: following it every frame would
    /// change what SwiftUI watches at frame rate (`docs/features/rendering.md`).
    private func followWhilePlaying(_ scale: TimeScale, visible: CGFloat) async {
        guard state.isPlaying, scale.width > visible else { return }
        while !Task.isCancelled {
            let x = scale.x(state.time(at: .now))
            if x < scrollX || x > scrollX + visible - TimelineRuler.inset {
                scrollPosition.scrollTo(x: max(0, x - 2 * TimelineRuler.inset))
            }
            try? await Task.sleep(for: .milliseconds(250))
        }
    }

    /// Pinching zooms about the point between the fingers.
    private func pinch(visible: CGFloat) -> some Gesture {
        MagnifyGesture()
            .updating($pinchIsLive) { _, live, _ in live = true }
            .onChanged { value in
                // Once, at the start: the strip scrolls under the fingers as it zooms.
                if pinch == nil {
                    pinch = (TimelineRuler.clamped(zoom, width: visible, length: state.timeline.length), value.startLocation.x - scrollX)
                }
                zoom = TimelineRuler.clamped(pinch!.zoom * value.magnification, width: visible, length: state.timeline.length)
            }
            .onEnded { _ in pinch = nil }
    }
}
