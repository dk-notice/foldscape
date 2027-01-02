import AppKit
import SwiftUI

/// The Material Mask's band bar (step 70e-2; the Surface review, UI-033): a histogram of the
/// mask pattern's values in the picture, with the band drawn over it at the height of its
/// weight, sloping over the feather. Drag the band to slide it, an edge to widen or narrow it,
/// or press off the band to bring it to the pointer (`MaskBandBar` is the arithmetic). The
/// renderer reports the histogram (`DriverReadout`) while this view is on screen.
///
/// The bar runs along the span the histogram was counted on: 0…1 for a pattern that stays
/// inside it, the values in view for the others. During a drag the span is held, so the bar's
/// ends don't move under the pointer. A band that reaches past an end (one converted from a
/// material driver does) is cut off there, with an arrow in the margin.
///
/// One drag is one undo step (`EditDrag`), as on every bar of the inspector.
struct MaskBandBarView: View {
    let state: AppState

    static let barHeight: CGFloat = 30
    /// How near an edge a press takes hold of it, in points.
    private static let edgeReach: CGFloat = 5

    @State private var isHovering = false
    @State private var isDragging = false
    /// The span while a drag is on; nil follows the histogram's.
    @State private var heldSpan: ClosedRange<Double>?
    /// Falls back to false if SwiftUI cancels the drag without `onEnded` (an app switch, an alert).
    @GestureState private var gestureIsLive = false
    /// The drag in progress, out of SwiftUI's sight: only the mask itself redraws at mouse rate.
    @State private var drag = Drag()

    private final class Drag {
        var edit = EditDrag()
        /// True from the press until the gesture ends.
        var isDown = false
        var part = MaskBandBar.Part.body
        /// The mask and the pointer's value when the button went down.
        var start = MaterialMask()
        var from = 0.0
        /// Where the pointer is now, for a drag that waited for a typed number to land.
        var to = 0.0
        var bar = MaskBandBar(span: MaskHistogram.unitSpan)

        var actionName: String {
            part == .lowEdge || part == .highEdge ? "Resize Mask Band" : "Move Mask Band"
        }
    }

    var body: some View {
        let readout = state.viewport.driverReadout
        let mask = state.scene.material.mask.clamped()
        let histogram = readout.maskHistogram
        let bar = MaskBandBar(span: heldSpan ?? histogram?.span ?? MaskHistogram.unitSpan)
        let isActive = isHovering || isDragging
        VStack(spacing: 1) {
            GeometryReader { geometry in
                let inset = GradientRampEditor.barInset
                let width = max(geometry.size.width - inset * 2, 1)
                Canvas { context, size in
                    draw(mask, histogram, on: bar, isActive: isActive, in: &context, size: size)
                }
                .contentShape(.rect)
                .onHover { isHovering = $0 }
                .gesture(dragGesture(bar: bar, inset: inset, width: width))
            }
            .frame(height: Self.barHeight)
            // Only drawn: presses and drags are the bar's.
            .overlay { MaskBandTick(viewport: state.viewport, bar: bar).allowsHitTesting(false) }
            HStack {
                Text(Self.endLabel(bar.span.lowerBound))
                Spacer()
                Text(Self.endLabel(bar.span.upperBound))
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .padding(.horizontal, GradientRampEditor.barInset)
            .accessibilityHidden(true)
        }
        .onAppear { readout.maskIsWanted = true }
        .onDisappear {
            readout.maskIsWanted = false
            // The eyedropper works on the bar in view: it goes off with it.
            state.viewport.maskEyedropperIsOn = false
            isHovering = false
            if drag.edit.viewWentAway() { endDrag() }
            drag.isDown = false
        }
        .onChange(of: gestureIsLive) { _, live in
            if !live { gestureEnded() }
        }
        .help("The band on the mask pattern's values, over a histogram of the values in view: a peak is a value much of the fractal has. Drag the band to move it, an edge to widen or narrow it, or click off the band to bring it there. An arrow at an end: the band carries on past it.")
        .accessibilityElement()
        .accessibilityLabel("Mask band")
        .accessibilityValue("Position \(Self.endLabel(mask.position)), width \(Self.endLabel(mask.width))")
    }

    private static func endLabel(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    // MARK: Drawing

    private func draw(_ mask: MaterialMask, _ histogram: MaskHistogram?, on bar: MaskBandBar, isActive: Bool,
                      in context: inout GraphicsContext, size: CGSize) {
        let inset = GradientRampEditor.barInset
        let width = max(size.width - inset * 2, 1)
        let track = CGRect(x: inset, y: 0, width: width, height: size.height)
        func x(_ fraction: Double) -> CGFloat { inset + CGFloat(fraction) * width }
        context.fill(Path(roundedRect: track, cornerRadius: 3), with: .style(.primary.opacity(0.07)))

        var inTrack = context
        inTrack.clip(to: Path(roundedRect: track, cornerRadius: 3))
        // The band, as tall at each value as its weight there.
        let outline = bar.outline(of: mask)
        let top = size.height - 1
        var band = Path()
        band.move(to: CGPoint(x: x(outline[0].fraction), y: size.height))
        for corner in outline {
            band.addLine(to: CGPoint(x: x(corner.fraction), y: size.height - CGFloat(corner.weight) * top))
        }
        band.addLine(to: CGPoint(x: x(outline[outline.count - 1].fraction), y: size.height))
        band.closeSubpath()
        inTrack.fill(band, with: .style(.tint.opacity(isActive ? 0.42 : 0.28)))

        // The histogram, on the span it was counted along (the bar's own but during a drag).
        if let histogram, histogram.total > 0 {
            let heights = histogram.heights
            let low = histogram.span.lowerBound
            let step = (histogram.span.upperBound - low) / Double(heights.count)
            var bars = Path()
            for (index, height) in heights.enumerated() where height > 0 {
                let left = x(bar.fraction(of: low + Double(index) * step))
                let right = x(bar.fraction(of: low + Double(index + 1) * step))
                let tall = max(CGFloat(height) * (size.height - 6), 1)
                bars.addRect(CGRect(x: left, y: size.height - tall, width: max(right - left, 0.5), height: tall))
            }
            inTrack.fill(bars, with: .style(.secondary.opacity(0.85)))
        }

        // The band's edges and its middle.
        inTrack.stroke(band, with: .style(.tint), lineWidth: 1)
        var middle = Path()
        let center = x(bar.fraction(of: mask.position))
        middle.move(to: CGPoint(x: center, y: size.height - 5))
        middle.addLine(to: CGPoint(x: center, y: size.height))
        inTrack.stroke(middle, with: .style(.tint), lineWidth: 2)

        // An arrow in the margin where the band carries on past the bar's end.
        var arrows = Path()
        let mid = size.height / 2
        if bar.fraction(of: mask.lowEdge) < 0 {
            arrows.move(to: CGPoint(x: inset - 2, y: mid - 4))
            arrows.addLine(to: CGPoint(x: inset - 6, y: mid))
            arrows.addLine(to: CGPoint(x: inset - 2, y: mid + 4))
            arrows.closeSubpath()
        }
        if bar.fraction(of: mask.highEdge) > 1 {
            let edge = inset + width
            arrows.move(to: CGPoint(x: edge + 2, y: mid - 4))
            arrows.addLine(to: CGPoint(x: edge + 6, y: mid))
            arrows.addLine(to: CGPoint(x: edge + 2, y: mid + 4))
            arrows.closeSubpath()
        }
        context.fill(arrows, with: .style(.tint))
    }

    // MARK: Dragging

    private func dragGesture(bar: MaskBandBar, inset: CGFloat, width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($gestureIsLive) { _, live, _ in live = true }
            .onChanged { gesture in
                if !drag.isDown {
                    drag.isDown = true
                    drag.bar = bar
                    drag.start = state.scene.material.mask.clamped()
                    drag.from = bar.value(atFraction: Double((gesture.startLocation.x - inset) / width))
                    drag.part = bar.part(at: bar.fraction(of: drag.from), of: drag.start,
                                         reach: Double(Self.edgeReach / width))
                }
                drag.to = drag.bar.value(atFraction: Double((gesture.location.x - inset) / width))
                // A press on the band that hasn't moved yet changes nothing: no undo step.
                if !drag.edit.isOpen, !drag.edit.isWaitingForTyping,
                   drag.bar.dragged(drag.start, by: drag.part, from: drag.from, to: drag.to) == drag.start { return }
                switch drag.edit.moved(isTyping: FileMenu.isTyping, drops: DroppedEditDrags.count) {
                case .open:
                    beginDrag()
                    apply()
                case .waitForTyping:
                    // A number being typed lands first, as its own undo step; the drag then
                    // starts from the mask with that number in it.
                    FileMenu.afterEditing {
                        let after = drag.edit.typingLanded(drops: DroppedEditDrags.count)
                        guard after != .calledOff else { return }
                        drag.start = state.scene.material.mask.clamped()
                        beginDrag()
                        apply()
                        // Released during the wait: the step just opened is closed again, here
                        // and in `drag.edit`, or the next drag would find it open.
                        if after == .openThenEnd, drag.edit.viewWentAway() { endDrag() }
                    }
                case .underway:
                    if drag.edit.isOpen { apply() }
                case .dropped:
                    // An undo with the button still down dropped this drag: the rest of it moves nothing.
                    break
                }
            }
            .onEnded { _ in gestureEnded() }
    }

    private func beginDrag() {
        isDragging = true
        heldSpan = drag.bar.span
        state.beginEditDrag()
    }

    private func apply() {
        let moved = drag.bar.dragged(drag.start, by: drag.part, from: drag.from, to: drag.to)
        let current = state.scene.material.mask
        guard moved.position != current.position || moved.width != current.width else { return }
        state.change(\.material.mask, actionName: drag.actionName) {
            $0.position = moved.position
            $0.width = moved.width
        }
    }

    /// The gesture ended, or SwiftUI cancelled it.
    private func gestureEnded() {
        drag.isDown = false
        if drag.edit.gestureEnded() { endDrag() }
    }

    private func endDrag() {
        isDragging = false
        heldSpan = nil
        state.endEditDrag(actionName: drag.actionName)
    }
}

/// The mask eyedropper's tick over the band bar (step 70e-2): the value the mask's pattern has
/// under the pointer. It follows the mouse, so it is the gradient ramp's tick layer, moved
/// outside SwiftUI (`ViewportState.onProbedMaskValue`); hidden for a value past the bar's ends.
struct MaskBandTick: NSViewRepresentable {
    let viewport: ViewportState
    let bar: MaskBandBar

    final class Coordinator {
        let viewport: ViewportState
        var bar: MaskBandBar
        init(viewport: ViewportState, bar: MaskBandBar) {
            self.viewport = viewport
            self.bar = bar
        }

        func place(_ value: Double?) -> Double? {
            guard let value else { return nil }
            let fraction = bar.fraction(of: value)
            return (0...1).contains(fraction) ? fraction : nil
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(viewport: viewport, bar: bar) }

    func makeNSView(context: Context) -> GradientRampTick.TickView {
        let view = GradientRampTick.TickView()
        let coordinator = context.coordinator
        view.position = coordinator.place(viewport.probedMaskValue)
        viewport.onProbedMaskValue = { [weak view] in view?.position = coordinator.place($0) }
        viewport.probedMaskValueOwner = view
        return view
    }

    func updateNSView(_ view: GradientRampTick.TickView, context: Context) {
        // The bar's span may have changed under a tick that is showing.
        guard context.coordinator.bar != bar else { return }
        context.coordinator.bar = bar
        view.position = context.coordinator.place(viewport.probedMaskValue)
    }

    static func dismantleNSView(_ view: GradientRampTick.TickView, coordinator: Coordinator) {
        guard coordinator.viewport.probedMaskValueOwner === view else { return }
        coordinator.viewport.onProbedMaskValue = nil
    }
}
