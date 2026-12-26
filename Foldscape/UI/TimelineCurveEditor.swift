import AppKit
import SwiftUI

/// Toggleable Spline Curve Editor inside the Timeline strip (step 57b):
/// plots any numeric scene parameter over time with direct 2D key dragging (horizontal time +
/// vertical value), draggable per-key cubic Bézier timing handles, `Smooth Tangents`, and
/// `Init Keys [0,1]`.
///
/// Shares the ruler's zoom, pinch, scroll anchoring, and zero-SwiftUI-churn `PlaybackCursor`
/// (`ClockLayerView`) so playback stays at full frame rate.
struct TimelineCurveEditor: View {
    @Bindable var state: AppState
    @Binding var zoom: CGFloat
    @Binding var rulerWidth: CGFloat

    static let plotHeight: CGFloat = 156
    static let totalHeight: CGFloat = TimelineRuler.rulerHeight + plotHeight
    private static let railWidth: CGFloat = 152
    private static let yAxisWidth: CGFloat = 46
    private static let plotVerticalPadding: CGFloat = 18
    private static let keySize: CGFloat = 10
    private static let keyHitSize: CGFloat = 20
    private static let handleSize: CGFloat = 7
    private static let handleHitSize: CGFloat = 18
    private static let snapDistance: CGFloat = 6

    @State private var scrollPosition = ScrollPosition(edge: .leading)
    @State private var scrollX: CGFloat = 0
    @State private var pinch: (zoom: CGFloat, anchor: CGFloat)?
    @State private var snapped: Double?

    /// Active 2D key drag state; freezes Y-axis bounds while dragging vertically so the curve
    /// never fights the mouse.
    @State private var keyDrag: KeyDragState?
    /// Active cubic Bézier handle drag state.
    @State private var handleDrag: HandleDragState?
    /// Reset automatically to `false` if SwiftUI cancels a drag mid-flight (app switch, alert)
    /// so `AppState.beforeDrag` never stays open when `.onEnded` does not fire.
    @GestureState private var keyGestureIsLive = false
    @GestureState private var handleGestureIsLive = false
    /// A key or handle drag started while typing waits for the typed value to commit first.
    @State private var typingHandoff = TypingHandoff()

    private struct KeyDragState {
        let id: UUID
        let startTime: Double
        let startValue: Double
        let startPlotValue: Double
        /// Allowed unrolled range during a wrapping-angle drag so vertical dragging never
        /// flips across the ±180° seam mid-drag.
        let angleClampRange: ClosedRange<Double>?
        let movesCursor: Bool
        let frozenYScale: YScale
        var lastTime: Double
        var lastValue: Double
    }

    private struct HandleDragState {
        enum Side { case incoming, outgoing }
        let id: UUID
        let side: Side
        let startHandle: CurveHandle
        let segmentDx: CGFloat
        let segmentDy: CGFloat
        let frozenYScale: YScale
        var currentHandle: CurveHandle
    }

    var body: some View {
        let param = state.activeCurveParameter
        let plot = state.timeline.curvePlot(for: param, over: state.liveScene)
        let yScale = keyDrag?.frozenYScale
            ?? handleDrag?.frozenYScale
            ?? YScale.fit(plot: plot, parameter: param, height: Self.plotHeight)

        HStack(alignment: .top, spacing: 0) {
            leftRail(parameter: param, plot: plot)
                .frame(width: Self.railWidth, height: Self.totalHeight, alignment: .topLeading)

            yAxisGutter(parameter: param, yScale: yScale)
                .frame(width: Self.yAxisWidth, height: Self.totalHeight)

            graphArea(parameter: param, plot: plot, yScale: yScale)
                .frame(minWidth: 160, minHeight: Self.totalHeight, maxHeight: Self.totalHeight)
        }
        .onChange(of: keyGestureIsLive) { _, live in
            if !live { endKeyDrag() }
        }
        .onChange(of: handleGestureIsLive) { _, live in
            if !live { endHandleDrag() }
        }
        .onDisappear {
            endKeyDrag()
            endHandleDrag()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Spline Curve Editor")
    }

    // MARK: Left Control Rail

    private func leftRail(parameter: CurveParameter, plot: Timeline.CurvePlot) -> some View {
        let animated = CurveParameter.animated(in: state.timeline)
        let available = CurveParameter.available(in: state.timeline, live: state.liveScene)
        let grouped = Dictionary(grouping: available, by: \.track)

        return VStack(alignment: .leading, spacing: 6) {
            zoomButtons
                .frame(height: TimelineRuler.rulerHeight)

            Menu {
                if !animated.isEmpty {
                    Section("Animated (\(animated.count))") {
                        ForEach(animated) { item in
                            Button {
                                state.timelineView.selectedCurveParameterID = item.id
                            } label: {
                                if item.id == parameter.id {
                                    Label("\(item.track.title): \(item.label)", systemImage: "checkmark")
                                } else {
                                    Text("\(item.track.title): \(item.label)")
                                }
                            }
                        }
                    }
                    Divider()
                }
                Section("All Parameters") {
                    ForEach(Track.Name.allCases, id: \.self) { trackName in
                        if let items = grouped[trackName], !items.isEmpty {
                            Menu(trackName.title) {
                                ForEach(items) { item in
                                    Button {
                                        state.timelineView.selectedCurveParameterID = item.id
                                    } label: {
                                        if item.id == parameter.id {
                                            Label(item.label, systemImage: "checkmark")
                                        } else {
                                            Text(item.label)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(animated.contains(parameter) ? Color.accentColor : Color.secondary.opacity(0.5))
                        .frame(width: 6, height: 6)
                    Text(parameter.label)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 2)
                }
            }
            .menuStyle(.borderlessButton)
            .padding(.horizontal, 7)
            .frame(maxWidth: .infinity, minHeight: 22, maxHeight: 22, alignment: .leading)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.primary.opacity(0.12), lineWidth: 1))
            .help("Choose which numeric parameter to plot and sculpt in the Spline Curve Editor.")
            .accessibilityLabel("Curve Parameter")
            .accessibilityValue(parameter.label)

            VStack(alignment: .leading, spacing: 4) {
                Button {
                    FileMenu.afterEditing { state.smoothTangents(for: parameter) }
                } label: {
                    Label("Smooth Tangents", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                        .font(.caption.weight(.medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .disabled(!state.canSmoothTangents)
                .help("Compute smooth, overshoot-free cubic Bézier handles across this parameter's keys (Fritsch–Butland monotone slopes).")

                Button {
                    FileMenu.afterEditing { state.initCurveKeys(for: parameter) }
                } label: {
                    Label("Init Keys [0,1]", systemImage: "plus.diamond")
                        .font(.caption.weight(.medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .disabled(!state.canInitCurveKeys)
                .help("Add keys at the start (0 s) and end of the clip for the \(parameter.track.title) track using current values, preserving any middle keys.")
            }

            Spacer(minLength: 2)

            railStatus(parameter: parameter, keyCount: plot.keys.count)
        }
        .padding(.trailing, 8)
    }

    @ViewBuilder
    private func railStatus(parameter: CurveParameter, keyCount: Int) -> some View {
        if let drag = keyDrag {
            Text("\(TimelineRuler.label(drag.lastTime)) s · \(parameter.format(drag.lastValue))")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(1)
        } else if let handle = handleDrag {
            let prefix = handle.side == .outgoing ? "Out" : "In"
            Text("\(prefix) \(handle.currentHandle.dx.formatted(.number.precision(.fractionLength(2)))), \(handle.currentHandle.dy.formatted(.number.precision(.fractionLength(2))))")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(1)
        } else {
            Text(keyCount == 0
                 ? "No keys on \(parameter.track.title)"
                 : "\(keyCount) \(keyCount == 1 ? "key" : "keys") · \(parameter.track.title)")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var zoomButtons: some View {
        let length = state.timeline.length
        let current = TimelineRuler.clamped(zoom, width: rulerWidth, length: length)
        let most = TimelineRuler.clamped(.infinity, width: rulerWidth, length: length)
        return HStack(spacing: 4) {
            Button { zoom = max(1, current / 2) } label: { Image(systemName: "minus.magnifyingglass") }
                .disabled(current <= 1)
                .help("Zoom the curve ruler out")
                .accessibilityLabel("Zoom Out")
            Button { zoom = min(most, current * 2) } label: { Image(systemName: "plus.magnifyingglass") }
                .disabled(current >= most)
                .help("Zoom the curve ruler in; scroll sideways or pinch to move and zoom")
                .accessibilityLabel("Zoom In")
            Button { zoom = 1 } label: { Image(systemName: "arrow.left.and.right") }
                .disabled(current <= 1)
                .help("Fit the whole clip in the curve editor")
                .accessibilityLabel("Zoom to Fit")
        }
        .buttonStyle(.borderless)
        .font(.system(size: 11))
    }

    // MARK: Y-Axis Gutter

    private func yAxisGutter(parameter: CurveParameter, yScale: YScale) -> some View {
        let labeledTicks = yScale.ticks.reduce(into: [(y: CGFloat, text: String)]()) { result, tick in
            let text = parameter.format(tick.displayValue)
            if result.last?.text != text {
                result.append((tick.y, text))
            }
        }
        return ZStack(alignment: .topTrailing) {
            ForEach(Array(labeledTicks.enumerated()), id: \.offset) { _, tick in
                Text(tick.text)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
                    .offset(x: -5, y: TimelineRuler.rulerHeight + tick.y - 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .accessibilityHidden(true)
    }

    // MARK: Scrollable Graph Canvas

    private func graphArea(parameter: CurveParameter, plot: Timeline.CurvePlot, yScale: YScale) -> some View {
        GeometryReader { geometry in
            let visible = geometry.size.width
            let scale = TimeScale(width: visible * TimelineRuler.clamped(zoom, width: visible, length: state.timeline.length),
                                  length: state.timeline.length)
            let selectedID = selectedKeyID(for: parameter, plot: plot)

            ScrollView(.horizontal) {
                ZStack(alignment: .topLeading) {
                    canvasLayer(parameter: parameter, plot: plot, timeScale: scale, yScale: yScale,
                                selectedID: selectedID, from: scrollX, width: visible)

                    scrubAndInsertSurface(parameter: parameter, timeScale: scale, yScale: yScale)

                    // Draggable cubic Bézier timing handles on non-flat segments.
                    handleLayer(parameter: parameter, plot: plot, timeScale: scale, yScale: yScale,
                                selectedID: selectedID)

                    // Draggable key dots.
                    ForEach(plot.keys) { key in
                        keyDot(key, plot: plot, parameter: parameter, timeScale: scale, yScale: yScale,
                               isSelected: key.id == selectedID)
                    }

                    // Empty-track quiet hint.
                    if plot.keys.isEmpty {
                        Text("Click Init Keys [0,1] or double-click to start animating \(parameter.label)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(.bar.opacity(0.85), in: .capsule)
                            .frame(width: visible, height: Self.plotHeight)
                            .offset(x: scrollX, y: TimelineRuler.rulerHeight)
                            .allowsHitTesting(false)
                    }

                    // Zero-SwiftUI-churn playing cursor across ruler + plot height.
                    PlaybackCursor(x: scale.x, time: state.currentTime, isPlaying: state.isPlaying,
                                   playingTime: { [state] in state.time(at: .now) })
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .frame(width: scale.width, height: Self.totalHeight, alignment: .topLeading)
                .simultaneousGesture(pinchGesture(visible: visible))
            }
            .scrollPosition($scrollPosition)
            .scrollIndicators(scale.width > visible ? .automatic : .never)
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.x }) { _, x in scrollX = x }
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { rulerWidth = $0 }
            .onChange(of: scale.width) { old, new in
                rescroll(fromWidth: old, toWidth: new, visible: visible)
            }
            .onChange(of: state.currentTime) { _, time in
                keepInView(scale.x(time), visible: visible)
            }
            .task(id: Follow(isPlaying: state.isPlaying, width: scale.width, visible: visible)) {
                await followWhilePlaying(scale, visible: visible)
            }
            .sensoryFeedback(.alignment, trigger: snapped) { _, new in new != nil }
        }
        .background(.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.10), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func selectedKeyID(for parameter: CurveParameter, plot: Timeline.CurvePlot) -> UUID? {
        guard !state.isPlaying else { return nil }
        guard let moment = state.keyAtCursor else { return nil }
        let row = state.selectedKeyRow
        guard row.tracks.contains(parameter.track) else { return nil }
        return plot.keys.first { Timeline.isSameMoment($0.time, moment.time) }?.id
    }

    // MARK: Drawing (Grid, Curve & Tangent Stems)

    private func canvasLayer(
        parameter: CurveParameter,
        plot: Timeline.CurvePlot,
        timeScale: TimeScale,
        yScale: YScale,
        selectedID: UUID?,
        from left: CGFloat,
        width: CGFloat
    ) -> some View {
        let clampedLeft = max(0, min(left, timeScale.width - width) - TimelineRuler.inset)
        let drawWidth = max(1, min(width + 2 * TimelineRuler.inset, timeScale.width - clampedLeft))
        let topY = TimelineRuler.rulerHeight

        return Canvas { context, _ in
            context.translateBy(x: -clampedLeft, y: 0)

            // Ruler bottom hairline.
            var rulerBorder = Path()
            rulerBorder.move(to: CGPoint(x: clampedLeft, y: topY))
            rulerBorder.addLine(to: CGPoint(x: clampedLeft + drawWidth, y: topY))
            context.stroke(rulerBorder, with: .color(.secondary.opacity(0.22)), lineWidth: 1)

            // Time ticks + vertical gridlines.
            let step = timeScale.labelStep
            let minor = step / (step >= 1 && step.truncatingRemainder(dividingBy: 5) == 0 ? 5 : 2)
            let first = max(0, Int((timeScale.time(clampedLeft) / minor).rounded(.down)) - 1)
            let last = timeScale.time(clampedLeft + drawWidth)
            var index = first
            var time = Double(index) * minor
            while time <= last + 1e-9 {
                let x = timeScale.x(time)
                let isLabel = abs((time / step).rounded() * step - time) < 1e-6
                var tick = Path()
                tick.move(to: CGPoint(x: x, y: isLabel ? 14 : 17))
                tick.addLine(to: CGPoint(x: x, y: topY))
                context.stroke(tick, with: .color(.secondary.opacity(isLabel ? 0.8 : 0.35)), lineWidth: 1)
                if isLabel {
                    context.draw(Text(TimelineRuler.label(time)).font(.system(size: 9)).foregroundStyle(.secondary),
                                 at: CGPoint(x: x, y: 6), anchor: time == 0 ? .leading : .center)
                    var grid = Path()
                    grid.move(to: CGPoint(x: x, y: topY))
                    grid.addLine(to: CGPoint(x: x, y: Self.totalHeight))
                    context.stroke(grid, with: .color(.secondary.opacity(0.10)), lineWidth: 1)
                }
                index += 1
                time = Double(index) * minor
            }

            // Horizontal value gridlines.
            for tick in yScale.ticks {
                var hLine = Path()
                hLine.move(to: CGPoint(x: clampedLeft, y: topY + tick.y))
                hLine.addLine(to: CGPoint(x: clampedLeft + drawWidth, y: topY + tick.y))
                context.stroke(hLine, with: .color(.secondary.opacity(0.14)), lineWidth: 1)
            }
            if !parameter.isLogarithmic, yScale.plotMin < 0, yScale.plotMax > 0 {
                let zeroY = topY + yScale.y(forPlotValue: 0)
                var zeroLine = Path()
                zeroLine.move(to: CGPoint(x: clampedLeft, y: zeroY))
                zeroLine.addLine(to: CGPoint(x: clampedLeft + drawWidth, y: zeroY))
                context.stroke(zeroLine, with: .color(.secondary.opacity(0.24)), lineWidth: 1)
            }

            // Empty-track dashed live reference line.
            if plot.samples.isEmpty {
                let y = topY + yScale.y(forPlotValue: parameter.toPlotSpace(plot.liveValue))
                var line = Path()
                line.move(to: CGPoint(x: timeScale.x(0), y: y))
                line.addLine(to: CGPoint(x: timeScale.x(timeScale.length), y: y))
                context.stroke(line, with: .color(.secondary.opacity(0.4)),
                               style: StrokeStyle(lineWidth: 1.25, dash: [4, 4]))
                return
            }

            // Plotted curve stroke + translucent fill.
            var curvePath = Path()
            for (idx, sample) in plot.samples.enumerated() {
                let pt = CGPoint(x: timeScale.x(sample.time),
                                 y: topY + yScale.y(forPlotValue: parameter.toPlotSpace(sample.value)))
                if idx == 0 { curvePath.move(to: pt) } else { curvePath.addLine(to: pt) }
            }
            if let firstSample = plot.samples.first, let lastSample = plot.samples.last {
                var fillPath = curvePath
                fillPath.addLine(to: CGPoint(x: timeScale.x(lastSample.time), y: Self.totalHeight))
                fillPath.addLine(to: CGPoint(x: timeScale.x(firstSample.time), y: Self.totalHeight))
                fillPath.closeSubpath()
                context.fill(
                    fillPath,
                    with: .linearGradient(
                        Gradient(colors: [Color.accentColor.opacity(0.16), Color.accentColor.opacity(0.01)]),
                        startPoint: CGPoint(x: 0, y: topY),
                        endPoint: CGPoint(x: 0, y: Self.totalHeight)
                    )
                )
            }
            context.stroke(curvePath, with: .color(Color.accentColor),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            // Tangent stems for visible Bézier handles.
            for i in 0..<max(0, plot.keys.count - 1) {
                let from = plot.keys[i], to = plot.keys[i + 1]
                guard from.easing != .hold else { continue }
                let p0 = CGPoint(x: timeScale.x(from.time), y: topY + yScale.y(forPlotValue: parameter.toPlotSpace(from.value)))
                let p1 = CGPoint(x: timeScale.x(to.time), y: topY + yScale.y(forPlotValue: parameter.toPlotSpace(to.value)))
                guard abs(p1.y - p0.y) >= 2, p1.x - p0.x >= 4 else { continue }

                if from.id == selectedID || from.outHandle != nil {
                    let h = from.effectiveOutHandle
                    let hp = CGPoint(x: p0.x + h.dx * (p1.x - p0.x), y: p0.y + h.dy * (p1.y - p0.y))
                    var stem = Path()
                    stem.move(to: p0)
                    stem.addLine(to: hp)
                    let active = from.id == selectedID
                    context.stroke(stem, with: .color(active ? Color.accentColor.opacity(0.85) : .secondary.opacity(0.45)),
                                   lineWidth: active ? 1.25 : 1)
                }
                if to.id == selectedID || to.inHandle != nil {
                    let h = to.effectiveInHandle
                    let hp = CGPoint(x: p1.x - h.dx * (p1.x - p0.x), y: p1.y - h.dy * (p1.y - p0.y))
                    var stem = Path()
                    stem.move(to: p1)
                    stem.addLine(to: hp)
                    let active = to.id == selectedID
                    context.stroke(stem, with: .color(active ? Color.accentColor.opacity(0.85) : .secondary.opacity(0.45)),
                                   lineWidth: active ? 1.25 : 1)
                }
            }
        }
        .frame(width: drawWidth, height: Self.totalHeight)
        .offset(x: clampedLeft)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Interactive Handles

    @ViewBuilder
    private func handleLayer(
        parameter: CurveParameter,
        plot: Timeline.CurvePlot,
        timeScale: TimeScale,
        yScale: YScale,
        selectedID: UUID?
    ) -> some View {
        let topY = TimelineRuler.rulerHeight
        ForEach(0..<max(0, plot.keys.count - 1), id: \.self) { i in
            let from = plot.keys[i]
            let to = plot.keys[i + 1]
            let p0 = CGPoint(x: timeScale.x(from.time), y: topY + yScale.y(forPlotValue: parameter.toPlotSpace(from.value)))
            let p1 = CGPoint(x: timeScale.x(to.time), y: topY + yScale.y(forPlotValue: parameter.toPlotSpace(to.value)))
            let segDx = p1.x - p0.x
            let segDy = p1.y - p0.y

            if from.easing != .hold, abs(segDy) >= 2, segDx >= 4 {
                if from.id == selectedID || from.outHandle != nil {
                    let handle = from.effectiveOutHandle
                    let pos = CGPoint(x: p0.x + handle.dx * segDx, y: p0.y + handle.dy * segDy)
                    handleKnob(
                        keyID: from.id,
                        track: parameter.track,
                        side: .outgoing,
                        handle: handle,
                        segmentDx: segDx,
                        segmentDy: segDy,
                        yScale: yScale,
                        isSelected: from.id == selectedID
                    )
                    .offset(x: pos.x - Self.handleHitSize / 2, y: pos.y - Self.handleHitSize / 2)
                }
                if to.id == selectedID || to.inHandle != nil {
                    let handle = to.effectiveInHandle
                    let pos = CGPoint(x: p1.x - handle.dx * segDx, y: p1.y - handle.dy * segDy)
                    handleKnob(
                        keyID: to.id,
                        track: parameter.track,
                        side: .incoming,
                        handle: handle,
                        segmentDx: segDx,
                        segmentDy: segDy,
                        yScale: yScale,
                        isSelected: to.id == selectedID
                    )
                    .offset(x: pos.x - Self.handleHitSize / 2, y: pos.y - Self.handleHitSize / 2)
                }
            }
        }
    }

    private func handleKnob(
        keyID: UUID,
        track: Track.Name,
        side: HandleDragState.Side,
        handle: CurveHandle,
        segmentDx: CGFloat,
        segmentDy: CGFloat,
        yScale: YScale,
        isSelected: Bool
    ) -> some View {
        let isDraggingThis = handleDrag?.id == keyID && handleDrag?.side == side
        let strokeColor: Color = (isSelected || isDraggingThis) ? .accentColor : .secondary.opacity(0.75)
        return Circle()
            .fill(isDraggingThis ? Color.accentColor : Color(nsColor: .windowBackgroundColor))
            .overlay(Circle().strokeBorder(strokeColor, lineWidth: isSelected || isDraggingThis ? 1.6 : 1.2))
            .frame(width: Self.handleSize, height: Self.handleSize)
            .frame(width: Self.handleHitSize, height: Self.handleHitSize)
            .contentShape(.rect)
            .help(side == .outgoing
                  ? "Outgoing cubic Bézier timing handle: drag to reshape acceleration leaving this key."
                  : "Incoming cubic Bézier timing handle: drag to reshape deceleration arriving at this key.")
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .updating($handleGestureIsLive) { _, live, _ in live = true }
                    .onChanged { value in
                        // Require real movement so a plain click on a default handle never converts it
                        // into a custom handle or records an undo step.
                        guard handleDrag != nil || hypot(value.translation.width, value.translation.height) >= 1 else { return }
                        if handleDrag == nil {
                            guard startDragAfterTyping() else { return }
                            state.beginEditDrag()
                            handleDrag = HandleDragState(
                                id: keyID,
                                side: side,
                                startHandle: handle,
                                segmentDx: segmentDx,
                                segmentDy: segmentDy,
                                frozenYScale: yScale,
                                currentHandle: handle
                            )
                        }
                        guard var drag = handleDrag else { return }
                        let sign: CGFloat = drag.side == .outgoing ? 1 : -1
                        let nextDx = (drag.startHandle.dx + Double(sign * value.translation.width / drag.segmentDx)).clamped(to: CurveHandle.range)
                        let nextDy = (drag.startHandle.dy + Double(sign * value.translation.height / drag.segmentDy)).clamped(to: CurveHandle.range)
                        let updated = CurveHandle(dx: nextDx, dy: nextDy)
                        drag.currentHandle = updated
                        handleDrag = drag
                        if drag.side == .outgoing {
                            state.setCurveHandle(ofKeyID: keyID, in: track, outHandle: .some(updated))
                        } else {
                            state.setCurveHandle(ofKeyID: keyID, in: track, inHandle: .some(updated))
                        }
                    }
                    .onEnded { _ in
                        endHandleDrag()
                    }
            )
            .onDisappear {
                if handleDrag?.id == keyID && handleDrag?.side == side { endHandleDrag() }
            }
            .accessibilityElement()
            .accessibilityLabel(side == .outgoing ? "Outgoing Curve Handle" : "Incoming Curve Handle")
    }

    // MARK: Interactive Key Dots

    private func keyDot(
        _ key: Timeline.CurveKeyPoint,
        plot: Timeline.CurvePlot,
        parameter: CurveParameter,
        timeScale: TimeScale,
        yScale: YScale,
        isSelected: Bool
    ) -> some View {
        let x = timeScale.x(key.time)
        let y = TimelineRuler.rulerHeight + yScale.y(forPlotValue: parameter.toPlotSpace(key.value))
        let hasCustom = key.inHandle != nil || key.outHandle != nil
        let row = KeyRow.track(parameter.track)

        return ZStack {
            if hasCustom {
                Circle()
                    .strokeBorder(Color.accentColor.opacity(isSelected ? 0.55 : 0.35), lineWidth: 1.2)
                    .frame(width: Self.keySize + 5, height: Self.keySize + 5)
            }
            KeyMark(easing: key.easing)
                .fill(isSelected ? Color.accentColor : Color.primary.opacity(0.85))
                .overlay(
                    KeyMark(easing: key.easing)
                        .stroke(Color(nsColor: .windowBackgroundColor).opacity(0.85), lineWidth: 1)
                )
                .frame(width: Self.keySize, height: Self.keySize)
        }
        .frame(width: Self.keyHitSize, height: Self.keyHitSize)
        .contentShape(.rect)
        .opacity(key.isAbsent ? 0.45 : 1)
        .help(key.isAbsent
              ? "\(parameter.label): not on this key; holds \(parameter.format(key.value)) at \(TimelineRuler.label(key.time)) s · \(key.easing.name). Drag to move it in time (Option disables time snap)."
              : "\(parameter.label): \(parameter.format(key.value)) at \(TimelineRuler.label(key.time)) s · \(key.easing.name). Drag to move time and value (Shift locks axis, Option disables time snap).")
        .gesture(keyDragGesture(key, plot: plot, parameter: parameter, timeScale: timeScale, yScale: yScale))
        .contextMenu { keyContextMenu(key, parameter: parameter, row: row) }
        .onDisappear {
            if keyDrag?.id == key.id { endKeyDrag() }
        }
        .accessibilityElement()
        .accessibilityLabel("\(parameter.label) key at \(TimelineRuler.label(key.time)) seconds")
        .accessibilityValue("\(parameter.format(key.value)), \(key.easing.name)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { selectKey(key, track: parameter.track) }
        .offset(x: x - Self.keyHitSize / 2, y: y - Self.keyHitSize / 2)
    }

    /// True when a drag may begin now; while a number box is being typed in, ends the typing and
    /// returns false until its value has committed, so it keeps its own undo step.
    private func startDragAfterTyping() -> Bool {
        switch typingHandoff.request(isTyping: FileMenu.isTyping) {
        case .start:
            return true
        case .waitAndRelease:
            FileMenu.afterEditing { typingHandoff.release() }
            return false
        case .wait:
            return false
        }
    }

    private func keyDragGesture(
        _ key: Timeline.CurveKeyPoint,
        plot: Timeline.CurvePlot,
        parameter: CurveParameter,
        timeScale: TimeScale,
        yScale: YScale
    ) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($keyGestureIsLive) { _, live, _ in live = true }
            .onChanged { value in
                guard keyDrag != nil || hypot(value.translation.width, value.translation.height) >= 2 else { return }
                if keyDrag == nil {
                    guard startDragAfterTyping() else { return }
                    state.beginEditDrag()
                    let movesCursor = Timeline.isSameMoment(state.currentTime, key.time)
                    let angleClamp: ClosedRange<Double>?
                    if parameter.wrapsAngle {
                        if key.index > 0 {
                            let trackKeys = state.timeline.track(parameter.track).keys
                            let includesTurns = parameter.includesTurns
                            let turns = (includesTurns && trackKeys.indices.contains(key.index - 1))
                                ? Double(trackKeys[key.index - 1].turns) * 360 : 0
                            let base = plot.keys[key.index - 1].value + turns
                            angleClamp = (base - 179.5)...(base + 179.5)
                        } else {
                            angleClamp = -180...180
                        }
                    } else {
                        angleClamp = nil
                    }
                    keyDrag = KeyDragState(
                        id: key.id,
                        startTime: key.time,
                        startValue: key.value,
                        startPlotValue: parameter.toPlotSpace(key.value),
                        angleClampRange: angleClamp,
                        movesCursor: movesCursor,
                        frozenYScale: yScale,
                        lastTime: key.time,
                        lastValue: key.value
                    )
                }
                guard var drag = keyDrag else { return }
                let constrainAxis = NSEvent.modifierFlags.contains(.shift)
                // A key without the setting (an extra light it doesn't have) has no value to drag.
                let lockVertical = !key.isAbsent && constrainAxis && abs(value.translation.height) > abs(value.translation.width)
                let lockHorizontal = key.isAbsent || (constrainAxis && abs(value.translation.width) >= abs(value.translation.height))

                var targetTime: Double? = nil
                if lockVertical {
                    if abs(drag.lastTime - drag.startTime) > 1e-9 {
                        targetTime = drag.startTime
                    }
                } else {
                    let wanted = (drag.startTime + Double(value.translation.width / timeScale.pointsPerSecond))
                        .clamped(to: 0...timeScale.length)
                    let halfBelow = (wanted * 2).rounded(.down) / 2
                    var targets = [halfBelow, halfBelow + 0.5].filter { $0 <= timeScale.length }
                    if !drag.movesCursor { targets.append(state.currentTime) }
                    // Exclude the dragged key itself so it never snaps to its own moving position.
                    let otherTracks = Track.Name.allCases.filter { $0 != parameter.track }
                    targets += state.timeline.moments(in: otherTracks).map(\.time)
                    targets += state.timeline.track(parameter.track).keys.filter { $0.id != drag.id }.map(\.time)
                    targetTime = snap(wanted, to: targets, timeScale)
                }

                var targetValue: Double? = nil
                if lockHorizontal {
                    if abs(drag.lastValue - drag.startValue) > 1e-9 {
                        targetValue = drag.startValue
                    }
                } else {
                    let startY = drag.frozenYScale.y(forPlotValue: drag.startPlotValue)
                    let newY = startY + value.translation.height
                    let newPlot = drag.frozenYScale.plotValue(forY: newY)
                    var modelValue = parameter.fromPlotSpace(newPlot)
                    if let clamp = drag.angleClampRange {
                        modelValue = modelValue.clamped(to: clamp)
                    }
                    targetValue = modelValue
                }

                let actualTime = state.editCurveKey(
                    id: key.id,
                    parameter: parameter,
                    toTime: targetTime,
                    value: targetValue,
                    cursorFollows: drag.movesCursor
                )
                drag.lastTime = actualTime ?? (targetTime ?? drag.startTime)
                drag.lastValue = targetValue ?? drag.startValue
                keyDrag = drag
            }
            .onEnded { _ in
                if keyDrag == nil {
                    selectKey(key, track: parameter.track)
                }
                endKeyDrag()
            }
    }

    private func selectKey(_ key: Timeline.CurveKeyPoint, track: Track.Name) {
        FileMenu.afterEditing {
            state.currentTime = key.time
            state.selectedRow = .track(track)
            let changed = state.timeline.changedPaths(at: key.time, in: [track])
            if let tab = KeyRow.track(track).inspectorTab(forKeyChanging: changed) {
                state.workspace.inspectorTab = tab
            }
        }
    }

    @ViewBuilder
    private func keyContextMenu(_ key: Timeline.CurveKeyPoint, parameter: CurveParameter, row: KeyRow) -> some View {
        ForEach(Timeline.Easing.allCases, id: \.self) { easing in
            Toggle(easing.name, isOn: Binding(
                get: { key.easing == easing },
                set: { _ in FileMenu.afterEditing { state.setEasing(easing, ofKey: key.id, in: row) } }
            ))
        }
        if key.inHandle != nil || key.outHandle != nil {
            Divider()
            Button("Reset Custom Handles") {
                FileMenu.afterEditing { state.resetCurveHandles(ofKey: key.id, in: row) }
            }
        }
        Divider()
        Button("Duplicate Key") {
            FileMenu.afterEditing { state.duplicateKey(id: key.id, in: row) }
        }
        .disabled(state.timeline.index(of: key.id, in: row.tracks)
            .flatMap { state.timeline.duplicateTargetTime(forMomentAt: $0, in: row.tracks) } == nil)
        Button("Delete Key") {
            FileMenu.afterEditing { state.deleteKey(id: key.id, in: row) }
        }
    }

    private func endKeyDrag() {
        if keyDrag != nil { state.endEditDrag(actionName: "Edit Curve Key") }
        keyDrag = nil
        snapped = nil
    }

    private func endHandleDrag() {
        if handleDrag != nil { state.endEditDrag(actionName: "Edit Curve Handle") }
        handleDrag = nil
    }

    // MARK: Scrub & Double-Click Insert

    private func scrubAndInsertSurface(
        parameter: CurveParameter,
        timeScale: TimeScale,
        yScale: YScale
    ) -> some View {
        Color.clear
            .contentShape(.rect)
            .simultaneousGesture(
                SpatialTapGesture(count: 2)
                    .onEnded { value in
                        guard value.location.y >= TimelineRuler.rulerHeight else { return }
                        let time = timeScale.time(value.location.x)
                        let plotValue = yScale.plotValue(forY: value.location.y - TimelineRuler.rulerHeight)
                        let modelValue = parameter.fromPlotSpace(plotValue)
                        FileMenu.afterEditing {
                            state.addCurveKey(at: time, value: modelValue, parameter: parameter)
                        }
                    }
            )
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let time = snap(timeScale.time(value.location.x), to: state.timeline.moments.map(\.time), timeScale)
                        FileMenu.afterEditing { state.currentTime = time }
                    }
                    .onEnded { _ in snapped = nil }
            )
            .accessibilityElement()
            .accessibilityLabel("Curve time ruler")
            .accessibilityValue("\(TimelineRuler.label(state.currentTime)) seconds")
    }

    // MARK: Zoom & Scroll Helpers (matching TimelineRuler)

    private struct Follow: Hashable {
        let isPlaying: Bool
        let width, visible: CGFloat
    }

    private func rescroll(fromWidth old: CGFloat, toWidth new: CGFloat, visible: CGFloat) {
        let cursor = TimeScale(width: old, length: state.timeline.length).x(state.time(at: .now)) - scrollX
        let anchor = pinch?.anchor ?? ((0...visible).contains(cursor) ? cursor : visible / 2)
        scrollPosition.scrollTo(x: TimelineRuler.offset(keeping: anchor, at: scrollX, from: old, to: new, visible: visible))
    }

    private func keepInView(_ x: CGFloat, visible: CGFloat) {
        guard keyDrag == nil, handleDrag == nil, x < scrollX || x > scrollX + visible else { return }
        scrollPosition.scrollTo(x: max(0, x - visible / 2))
    }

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

    private func pinchGesture(visible: CGFloat) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                if pinch == nil {
                    pinch = (TimelineRuler.clamped(zoom, width: visible, length: state.timeline.length),
                             value.startLocation.x - scrollX)
                }
                zoom = TimelineRuler.clamped(pinch!.zoom * value.magnification, width: visible, length: state.timeline.length)
            }
            .onEnded { _ in pinch = nil }
    }

    private func snap(_ time: Double, to targets: [Double], _ scale: TimeScale) -> Double {
        guard !NSEvent.modifierFlags.contains(.option),
              let nearest = targets.min(by: { abs($0 - time) < abs($1 - time) }),
              abs(nearest - time) * scale.pointsPerSecond <= Self.snapDistance else {
            snapped = nil
            return time
        }
        snapped = nearest
        return nearest
    }

    // MARK: Scales

    private struct TimeScale {
        let width: CGFloat
        let length: Double

        var pointsPerSecond: CGFloat { max(1, width - 2 * TimelineRuler.inset) / length }
        func x(_ time: Double) -> CGFloat { TimelineRuler.inset + time * pointsPerSecond }
        func time(_ x: CGFloat) -> Double { ((x - TimelineRuler.inset) / pointsPerSecond).clamped(to: 0...length) }

        var labelStep: Double {
            let steps = [0.02, 0.05, 0.1, 0.25, 0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 1800]
            return steps.first { $0 * pointsPerSecond >= 44 } ?? 3600
        }
    }

    private struct YScale {
        struct Tick {
            let y: CGFloat
            let displayValue: Double
        }

        let plotMin: Double
        let plotMax: Double
        let height: CGFloat
        let isLogarithmic: Bool

        private var usableHeight: CGFloat { max(1, height - 2 * TimelineCurveEditor.plotVerticalPadding) }

        /// Maps a plotting-space value to vertical pixel position (top = max, bottom = min).
        func y(forPlotValue value: Double) -> CGFloat {
            let fraction = (value - plotMin) / max(plotMax - plotMin, 1e-9)
            return TimelineCurveEditor.plotVerticalPadding + (1 - fraction) * usableHeight
        }

        /// Maps a vertical pixel position back to plotting space.
        func plotValue(forY y: CGFloat) -> Double {
            let fraction = 1 - Double((y - TimelineCurveEditor.plotVerticalPadding) / usableHeight)
            return plotMin + fraction * (plotMax - plotMin)
        }

        var ticks: [Tick] {
            let values = [plotMax, 0.5 * (plotMin + plotMax), plotMin]
            return values.map { plotVal in
                let display = isLogarithmic ? exp(plotVal) : plotVal
                return Tick(y: y(forPlotValue: plotVal), displayValue: display)
            }
        }

        static func fit(plot: Timeline.CurvePlot, parameter: CurveParameter, height: CGFloat) -> YScale {
            let defaultLow = parameter.toPlotSpace(parameter.defaultDisplayRange.lowerBound)
            let defaultHigh = parameter.toPlotSpace(parameter.defaultDisplayRange.upperBound)

            var allPlotValues = plot.keys.map { parameter.toPlotSpace($0.value) }
            allPlotValues += plot.samples.map { parameter.toPlotSpace($0.value) }

            let lo: Double
            let hi: Double
            if let minV = allPlotValues.min(), let maxV = allPlotValues.max(), maxV - minV > 1e-6 {
                // Keep exact data bounds so Y-axis ticks show clean key extremes (e.g. 0° / 180° / 360°);
                // `plotVerticalPadding` reserves top/bottom room for key marks and handles.
                lo = minV
                hi = maxV
            } else {
                let anchor = allPlotValues.first ?? parameter.toPlotSpace(plot.liveValue)
                if anchor >= defaultLow && anchor <= defaultHigh {
                    lo = defaultLow
                    hi = defaultHigh
                } else {
                    let halfSpan = max(0.5 * (defaultHigh - defaultLow), 0.5)
                    lo = anchor - halfSpan
                    hi = anchor + halfSpan
                }
            }
            return YScale(plotMin: lo, plotMax: hi, height: height, isLogarithmic: parameter.isLogarithmic)
        }
    }
}
