import AppKit
import SwiftUI

/// The ruler in seconds (step 12d) with the keys on it and the cursor. Click or drag anywhere to
/// move the cursor; drag a key to retime it (one drag = one undo step); right-click a key for its
/// easing. Both snap: the cursor to keys, a key to half seconds and the cursor, within a few
/// points; hold Option to place freely.
///
/// Each key is its own small view (not drawn into the canvas), so it gets a tooltip, a context
/// menu and accessibility actions, which background computer use can press too.
struct TimelineRuler: View {
    let state: AppState

    /// Room at each end, so a key at 0 or at the end isn't cut in half.
    private static let inset: CGFloat = 8
    private static let height: CGFloat = 34
    private static let keySize: CGFloat = 11
    private static let snapDistance: CGFloat = 6

    /// The dragged key's time when its drag began; nil while no key is being dragged.
    @State private var dragStart: Double?
    /// Whether the cursor sat on the dragged key when its drag began (then it moves with it).
    @State private var dragMovesCursor = false
    /// What the cursor or key last snapped to: the trackpad ticks when it catches a new one.
    @State private var snapped: Double?

    var body: some View {
        GeometryReader { geometry in
            let scale = Scale(width: geometry.size.width, length: state.timeline.length)
            ZStack(alignment: .topLeading) {
                ticks(scale)
                scrubArea(scale)
                ForEach(state.timeline.keys) { key in
                    keyMark(key, scale)
                }
                cursor(scale)
            }
            .sensoryFeedback(.alignment, trigger: snapped) { _, new in new != nil }
        }
        .frame(height: Self.height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Timeline")
    }

    // MARK: Seconds ↔ points

    private struct Scale {
        let width: CGFloat
        let length: Double

        var pointsPerSecond: CGFloat { max(1, width - 2 * TimelineRuler.inset) / length }
        func x(_ time: Double) -> CGFloat { TimelineRuler.inset + time * pointsPerSecond }
        func time(_ x: CGFloat) -> Double { ((x - TimelineRuler.inset) / pointsPerSecond).clamped(to: 0...length) }

        /// Seconds between labelled ticks: the smallest of 0.1, 0.25, 0.5, 1, 2, 5, 10 … that
        /// leaves at least 44 points between labels.
        var labelStep: Double {
            let steps = [0.1, 0.25, 0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 1800]
            return steps.first { $0 * pointsPerSecond >= 44 } ?? 3600
        }
    }

    // MARK: Drawing

    private func ticks(_ scale: Scale) -> some View {
        Canvas { context, size in
            let step = scale.labelStep
            let minor = step / (step >= 1 && step.truncatingRemainder(dividingBy: 5) == 0 ? 5 : 2)
            var time = 0.0
            var index = 0
            while time <= scale.length + 1e-9 {
                let x = scale.x(time)
                let isLabel = abs((time / step).rounded() * step - time) < 1e-6
                var line = Path()
                line.move(to: CGPoint(x: x, y: isLabel ? 12 : 15))
                line.addLine(to: CGPoint(x: x, y: 18))
                context.stroke(line, with: .color(.secondary.opacity(isLabel ? 0.8 : 0.4)), lineWidth: 1)
                if isLabel {
                    context.draw(Text(Self.label(time)).font(.system(size: 9)).foregroundStyle(.secondary),
                                 at: CGPoint(x: x, y: 5), anchor: time == 0 ? .leading : .center)
                }
                index += 1
                time = Double(index) * minor
            }
            // The track the keys sit on.
            var track = Path()
            track.move(to: CGPoint(x: scale.x(0), y: 25))
            track.addLine(to: CGPoint(x: scale.x(scale.length), y: 25))
            context.stroke(track, with: .color(.secondary.opacity(0.35)), lineWidth: 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// "0", "2.5", "1:30": seconds, or minutes and seconds past a minute.
    static func label(_ time: Double) -> String {
        guard time >= 60 else { return time.formatted(.number.precision(.fractionLength(0...2))) }
        let seconds = Int(time.rounded())
        return "\(seconds / 60):" + String(format: "%02d", seconds % 60)
    }

    /// The cursor. While playing it follows the clock, drawn by a layer that moves with the screen's
    /// refresh (`ClockLayerView`), so SwiftUI doesn't lay out the window every frame.
    private func cursor(_ scale: Scale) -> some View {
        PlaybackCursor(x: scale.x, time: state.currentTime, isPlaying: state.isPlaying,
                       playingTime: { [state] in state.time(at: .now) })
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func keyMark(_ key: Timeline.Key, _ scale: Scale) -> some View {
        let isCurrent = state.keyAtCursor?.id == key.id
        return KeyMark(easing: key.easing)
            .fill(isCurrent ? Color.accentColor : Color.primary.opacity(0.75))
            .frame(width: Self.keySize, height: Self.keySize)
            // A bigger target than the mark itself.
            .frame(width: Self.keySize + 8, height: Self.keySize + 8)
            .contentShape(.rect)
            .help("Key at \(Self.label(key.time)) s · \(key.easing.explanation). Drag to retime; right-click for easing.")
            .gesture(drag(key, scale))
            .contextMenu { keyMenu(key) }
            .accessibilityElement()
            .accessibilityLabel("Key at \(Self.label(key.time)) seconds")
            .accessibilityValue(key.easing.name)
            .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { state.currentTime = key.time }
            .accessibilityAdjustableAction { direction in
                let step = direction == .increment ? 0.1 : -0.1
                FileMenu.afterEditing { state.retimeKey(id: key.id, to: key.time + step) }
            }
            .accessibilityActions {
                ForEach(Timeline.Easing.allCases, id: \.self) { easing in
                    Button(easing.name) { state.setEasing(easing, ofKey: key.id) }
                }
                Button("Delete Key") { state.deleteKey(id: key.id) }
            }
            // Offset, not `.position`: a positioned view fills the whole ruler, and so did its
            // accessibility frame (a click anywhere pressed the key).
            .offset(x: scale.x(key.time) - (Self.keySize + 8) / 2, y: 25 - (Self.keySize + 8) / 2)
    }

    @ViewBuilder private func keyMenu(_ key: Timeline.Key) -> some View {
        ForEach(Timeline.Easing.allCases, id: \.self) { easing in
            Toggle(easing.name, isOn: Binding(get: { key.easing == easing },
                                              set: { _ in state.setEasing(easing, ofKey: key.id) }))
        }
        Divider()
        Button("Delete Key") { state.deleteKey(id: key.id) }
    }

    // MARK: Gestures

    /// The ruler's own surface under the keys: click or drag to move the cursor. Its own
    /// accessibility element ("Time ruler", adjustable by a tenth of a second), so a click on the
    /// ruler is never taken for a click on a key.
    private func scrubArea(_ scale: Scale) -> some View {
        Color.clear
            .contentShape(.rect)
            .gesture(scrub(scale))
            .accessibilityElement()
            .accessibilityLabel("Time ruler")
            .accessibilityValue("\(Self.label(state.currentTime)) seconds")
            .accessibilityAdjustableAction { direction in
                state.currentTime += direction == .increment ? 0.1 : -0.1
            }
    }

    /// Click or drag on the ruler: the cursor follows, snapping to keys.
    private func scrub(_ scale: Scale) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                endTyping()
                let time = scale.time(value.location.x)
                state.currentTime = snap(time, to: state.timeline.keys.map(\.time), scale)
            }
            .onEnded { _ in snapped = nil }
    }

    /// Drag a key: it follows the mouse (stopping short of its neighbours), snapping to half
    /// seconds and the cursor. A click without moving puts the cursor on it.
    private func drag(_ key: Timeline.Key, _ scale: Scale) -> some Gesture {
        // In window coordinates: the key moves under the mouse, so in its own coordinates the
        // drag would seem to shrink as it goes.
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { value in
                guard dragStart != nil || abs(value.translation.width) >= 2 else { return }
                // The key moves during the drag: measure from where it was when the drag began.
                let start = dragStart ?? key.time
                let movesCursor = dragStart == nil ? state.keyAtCursor?.id == key.id : dragMovesCursor
                if dragStart == nil {
                    endTyping()
                    dragStart = start
                    dragMovesCursor = movesCursor
                    state.beginEditDrag()
                }
                let wanted = (start + value.translation.width / scale.pointsPerSecond).clamped(to: 0...scale.length)
                var targets = Array(stride(from: 0.0, through: scale.length, by: 0.5))
                if !movesCursor { targets.append(state.currentTime) }
                state.retimeKey(id: key.id, to: snap(wanted, to: targets, scale), cursorFollows: movesCursor)
            }
            .onEnded { _ in
                if dragStart == nil {
                    state.currentTime = key.time  // a click
                } else {
                    state.endEditDrag(actionName: "Move Key")
                }
                dragStart = nil
                snapped = nil
            }
    }

    /// The nearest target within a few points of `time`, or `time` itself (always with Option held).
    private func snap(_ time: Double, to targets: [Double], _ scale: Scale) -> Double {
        guard !NSEvent.modifierFlags.contains(.option),
              let nearest = targets.min(by: { abs($0 - time) < abs($1 - time) }),
              abs(nearest - time) * scale.pointsPerSecond <= Self.snapDistance else {
            snapped = nil
            return time
        }
        snapped = nearest
        return nearest
    }

    /// A number box being typed in sends its value first, so the edit lands before the move.
    private func endTyping() { NSApp.keyWindow?.makeFirstResponder(nil) }
}

/// The ruler's cursor: a line with a small triangle on top, in the accent color.
private struct PlaybackCursor: NSViewRepresentable {
    /// Seconds → points across the ruler.
    let x: (Double) -> CGFloat
    /// The cursor's time while paused.
    let time: Double
    let isPlaying: Bool
    /// The time shown while playing, read every frame.
    let playingTime: () -> Double

    func makeNSView(context: Context) -> ClockLayerView {
        let view = ClockLayerView()
        let line = CAShapeLayer()
        line.lineWidth = 1.5
        line.fillColor = nil
        line.lineJoin = .round
        view.layer?.addSublayer(line)
        return view
    }

    func updateNSView(_ view: ClockLayerView, context: Context) {
        let x = self.x, time = self.time, isPlaying = self.isPlaying, playingTime = self.playingTime
        view.onFrame = { view in
            guard let line = view.layer?.sublayers?.first as? CAShapeLayer else { return }
            let position = x(isPlaying ? playingTime() : time)
            let height = view.bounds.height
            view.updateLayers {
                line.strokeColor = NSColor.controlAccentColor.cgColor
                let path = CGMutablePath()
                path.move(to: CGPoint(x: position, y: 10))
                path.addLine(to: CGPoint(x: position, y: height))
                path.move(to: CGPoint(x: position - 4, y: 9))
                path.addLine(to: CGPoint(x: position + 4, y: 9))
                path.addLine(to: CGPoint(x: position, y: 14))
                path.closeSubpath()
                line.frame = view.bounds
                line.path = path
            }
        }
        view.isRunning = isPlaying
        view.onFrame(view)
    }
}
