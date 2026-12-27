import AppKit
import SwiftUI

/// The histogram over the gradient ramp (step 70b-2): how much of the fractal in view each part
/// of the ramp colors, drawn on the ramp's own axis so a peak stands over the stops that color
/// that much of the picture. The renderer reports it (`DriverReadout`) while this view is on screen.
///
/// In Clamp mode, an orange cap at either end counts what lies below Min or above Max: surface
/// the first or last stop colors flat, which widening the range would spread over the ramp.
struct GradientHistogramView: View {
    let readout: DriverReadout

    static let height: CGFloat = 24

    var body: some View {
        let heights = readout.histogram?.heights
        Canvas { context, size in
            let inset = GradientRampEditor.barInset
            let width = max(size.width - inset * 2, 1)
            let floor = size.height - 0.5
            var baseline = Path()
            baseline.move(to: CGPoint(x: inset, y: floor))
            baseline.addLine(to: CGPoint(x: inset + width, y: floor))
            context.stroke(baseline, with: .style(.tertiary), lineWidth: 1)
            guard let heights else { return }
            let binWidth = width / CGFloat(heights.bins.count)
            var bars = Path()
            for (index, height) in heights.bins.enumerated() where height > 0 {
                let tall = max(CGFloat(height) * (size.height - 1), 1)
                bars.addRect(CGRect(x: inset + CGFloat(index) * binWidth, y: size.height - tall,
                                    width: binWidth, height: tall))
            }
            context.fill(bars, with: .style(.secondary))
            var caps = Path()
            for (height, x) in [(heights.below, inset - 5), (heights.above, inset + width + 2)] where height > 0 {
                let tall = min(max(CGFloat(height) * (size.height - 1), 2), size.height)
                caps.addRect(CGRect(x: x, y: size.height - tall, width: 3, height: tall))
            }
            context.fill(caps, with: .color(.orange))
        }
        .frame(height: Self.height)
        .onAppear { readout.isWanted = true }
        .onDisappear { readout.isWanted = false }
        .help("How much of the fractal in view each part of the gradient colors: a peak stands over the stops that color the most. In Clamp mode an orange bar at an end counts the surface below Min or above Max.")
        .accessibilityLabel("Gradient histogram")
        .accessibilityValue(heights == nil ? "No gradient color in view" : "Showing")
    }
}

/// The eyedropper's tick over the histogram and the ramp's bar (step 70b-2): where the surface
/// under the pointer gets its color. It follows the mouse, so it is a layer moved outside SwiftUI
/// (`ViewportState.onProbedRampPosition`), like the timeline's cursor (`ClockLayerView`): nothing
/// SwiftUI watches changes at mouse rate.
struct GradientRampTick: NSViewRepresentable {
    let viewport: ViewportState

    final class Coordinator {
        let viewport: ViewportState
        init(viewport: ViewportState) { self.viewport = viewport }
    }

    func makeCoordinator() -> Coordinator { Coordinator(viewport: viewport) }

    func makeNSView(context: Context) -> TickView {
        let view = TickView()
        view.position = viewport.probedRampPosition
        viewport.onProbedRampPosition = { [weak view] in view?.position = $0 }
        viewport.probedRampPositionOwner = view
        return view
    }

    func updateNSView(_ view: TickView, context: Context) {}

    static func dismantleNSView(_ view: TickView, coordinator: Coordinator) {
        guard coordinator.viewport.probedRampPositionOwner === view else { return }
        coordinator.viewport.onProbedRampPosition = nil
    }

    final class TickView: NSView {
        /// Where along the ramp the tick stands, 0…1; nil hides it.
        var position: Double? {
            didSet { place() }
        }
        private let halo = CALayer()
        private let line = CALayer()

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            // White on a dark halo reads over any ramp color and in light or dark appearance.
            halo.backgroundColor = NSColor.black.withAlphaComponent(0.6).cgColor
            line.backgroundColor = NSColor.white.cgColor
            for sublayer in [halo, line] {
                // No quarter-second slide per move: the tick would trail the pointer.
                sublayer.actions = ["position": NSNull(), "bounds": NSNull(), "frame": NSNull(), "hidden": NSNull()]
                sublayer.isHidden = true
                layer?.addSublayer(sublayer)
            }
        }

        required init?(coder: NSCoder) { fatalError("Not used from a nib") }

        /// Only draws: clicks and drags reach the ramp underneath.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func layout() {
            super.layout()
            place()
        }

        private func place() {
            guard let position else {
                halo.isHidden = true
                line.isHidden = true
                return
            }
            let inset = GradientRampEditor.barInset
            let x = inset + CGFloat(position) * max(bounds.width - inset * 2, 1)
            halo.frame = CGRect(x: x - 1.5, y: 0, width: 3, height: bounds.height)
            line.frame = CGRect(x: x - 0.5, y: 0, width: 1, height: bounds.height)
            halo.isHidden = false
            line.isHidden = false
        }
    }
}
