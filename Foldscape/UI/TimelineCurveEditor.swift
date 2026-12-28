import AppKit
import SwiftUI

/// Toggleable Spline Curve Editor inside the Timeline strip (step 57b):
/// plots any numeric scene parameter over time with direct 2D key dragging (horizontal time +
/// vertical value), draggable per-key cubic Bézier timing handles, `Smooth Tangents`, and
/// `Init Keys [0,1]`.
///
/// Drawn on the ruler's own strip of time (`TimeScroll`: zoom, pinch, scroll anchoring) with
/// its zero-SwiftUI-churn `PlaybackCursor` (`ClockLayerView`), so playback stays at full frame rate.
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

    /// What the cursor or key last snapped to: the trackpad ticks when it catches a new one.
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
        RulerZoomButtons(zoom: $zoom, width: rulerWidth, length: state.timeline.length,
                         help: ("Zoom the curve ruler out",
                                "Zoom the curve ruler in; scroll sideways or pinch to move and zoom",
                                "Fit the whole clip in the curve editor"))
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
        TimeScroll(state: state, zoom: $zoom, height: Self.totalHeight,
                   isDragging: { keyDrag != nil || handleDrag != nil }) { scale, scrollX, visible in
            let selectedID = selectedKeyID(for: parameter, plot: plot)
            let handles = handlePlaces(parameter: parameter, plot: plot, timeScale: scale, yScale: yScale,
                                       selectedID: selectedID)

            canvasLayer(parameter: parameter, plot: plot, timeScale: scale, yScale: yScale,
                        handles: handles, from: scrollX, width: visible)

            scrubAndInsertSurface(parameter: parameter, timeScale: scale, yScale: yScale)

            // Draggable cubic Bézier timing handles on non-flat segments.
            ForEach(handles) { place in
                handleKnob(place, track: parameter.track, yScale: yScale)
                    .offset(x: place.position.x - Self.handleHitSize / 2, y: place.position.y - Self.handleHitSize / 2)
            }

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
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { rulerWidth = $0 }
        .sensoryFeedback(.alignment, trigger: snapped) { _, new in new != nil }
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
        handles: [HandlePlace],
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
            timeScale.drawTicks(in: context, from: clampedLeft, width: drawWidth, minorOpacity: 0.35) { x in
                var grid = Path()
                grid.move(to: CGPoint(x: x, y: topY))
                grid.addLine(to: CGPoint(x: x, y: Self.totalHeight))
                context.stroke(grid, with: .color(.secondary.opacity(0.10)), lineWidth: 1)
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
            for place in handles {
                var stem = Path()
                stem.move(to: place.key)
                stem.addLine(to: place.position)
                context.stroke(stem, with: .color(place.isSelected ? Color.accentColor.opacity(0.85) : .secondary.opacity(0.45)),
                               lineWidth: place.isSelected ? 1.25 : 1)
            }
        }
        .frame(width: drawWidth, height: Self.totalHeight)
        .offset(x: clampedLeft)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Interactive Handles

    /// One Bézier timing handle that shows: where its key and its knob are in the graph, and
    /// the segment it shapes. The stems and the knobs are both drawn from these.
    private struct HandlePlace: Identifiable {
        /// The segment's place among the curve's, and the side: steady while a handle is dragged.
        struct ID: Hashable {
            let segment: Int
            let side: HandleDragState.Side
        }
        let id: ID
        let keyID: UUID
        let handle: CurveHandle
        let key: CGPoint
        let position: CGPoint
        let segmentDx: CGFloat
        let segmentDy: CGFloat
        let isSelected: Bool
        var side: HandleDragState.Side { id.side }
    }

    /// The handles of every segment that isn't held or flat: a key's outgoing and the next
    /// key's incoming one, each only on the selected key or where it was changed by hand.
    private func handlePlaces(
        parameter: CurveParameter,
        plot: Timeline.CurvePlot,
        timeScale: TimeScale,
        yScale: YScale,
        selectedID: UUID?
    ) -> [HandlePlace] {
        let topY = TimelineRuler.rulerHeight
        var places: [HandlePlace] = []
        for i in 0..<max(0, plot.keys.count - 1) {
            let from = plot.keys[i], to = plot.keys[i + 1]
            guard from.easing != .hold else { continue }
            let p0 = CGPoint(x: timeScale.x(from.time), y: topY + yScale.y(forPlotValue: parameter.toPlotSpace(from.value)))
            let p1 = CGPoint(x: timeScale.x(to.time), y: topY + yScale.y(forPlotValue: parameter.toPlotSpace(to.value)))
            let segDx = p1.x - p0.x, segDy = p1.y - p0.y
            guard abs(segDy) >= 2, segDx >= 4 else { continue }

            if from.id == selectedID || from.outHandle != nil {
                let handle = from.effectiveOutHandle
                places.append(HandlePlace(id: .init(segment: i, side: .outgoing), keyID: from.id, handle: handle, key: p0,
                                          position: CGPoint(x: p0.x + handle.dx * segDx, y: p0.y + handle.dy * segDy),
                                          segmentDx: segDx, segmentDy: segDy, isSelected: from.id == selectedID))
            }
            if to.id == selectedID || to.inHandle != nil {
                let handle = to.effectiveInHandle
                places.append(HandlePlace(id: .init(segment: i, side: .incoming), keyID: to.id, handle: handle, key: p1,
                                          position: CGPoint(x: p1.x - handle.dx * segDx, y: p1.y - handle.dy * segDy),
                                          segmentDx: segDx, segmentDy: segDy, isSelected: to.id == selectedID))
            }
        }
        return places
    }

    private func handleKnob(_ place: HandlePlace, track: Track.Name, yScale: YScale) -> some View {
        let keyID = place.keyID, side = place.side, handle = place.handle, isSelected = place.isSelected
        let segmentDx = place.segmentDx, segmentDy = place.segmentDy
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
              ? "\(parameter.label): off or not on this key; holds \(parameter.format(key.value)) at \(TimelineRuler.label(key.time)) s · \(key.easing.name). Drag to move it in time (Option disables time snap)."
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
            if let tab = KeyRow.track(track).inspectorTab(forKeyAt: key.time, in: state.timeline) {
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

    private func snap(_ time: Double, to targets: [Double], _ scale: TimeScale) -> Double {
        snapped = scale.snapTarget(for: time, among: targets)
        return snapped ?? time
    }

    // MARK: Value scale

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
