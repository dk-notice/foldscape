import AppKit
import SwiftUI

/// The ruler in seconds with the cursor, and under it a row of keys per `rows` entry: the All
/// keys row, then each lane's keys merged, and an opened lane's tracks. Click or drag anywhere to
/// move the cursor; click a key to select it; drag a key to retime it (one drag = one undo step):
/// on the All keys row every track's key there moves, on a lane or track row only its own.
/// Right-click a key for its easing. Both snap: the cursor to keys, a key to half seconds, the
/// cursor and (on a lane or track) other rows' keys, within a few points; hold Option to place freely. A key that changes nothing
/// against its track's key before it is drawn hollow.
///
/// Each key is its own small view (not drawn into the canvas), so it gets a tooltip, a context
/// menu and accessibility actions, which background computer use can press too.
struct TimelineRuler: View {
    let state: AppState
    /// The key rows from the top (`AppState.keyRows`).
    let rows: [KeyRow]

    /// Room at each end, so a key at 0 or at the end isn't cut in half.
    static let inset: CGFloat = 8
    /// The band of seconds and ticks above the rows.
    static let rulerHeight: CGFloat = 20
    static let rowHeight: CGFloat = 24
    private static let keySize: CGFloat = 11
    /// A key's click target, bigger than the mark itself.
    private static let hitSize: CGFloat = keySize + 10
    private static let snapDistance: CGFloat = 6

    static func height(rows: Int) -> CGFloat { rulerHeight + CGFloat(rows) * rowHeight }

    /// The middle of key row `index`.
    private static func rowY(_ index: Int) -> CGFloat { rulerHeight + (CGFloat(index) + 0.5) * rowHeight }

    /// The dragged key and its row, its time when its drag began, and whether the cursor sat on it then (then
    /// it moves with it); nil while no key is being dragged.
    @State private var keyDrag: (id: Timeline.Moment.ID, row: KeyRow, start: Double, movesCursor: Bool)?
    /// Resets automatically to `false` if SwiftUI cancels a key drag (e.g. app switch mid-drag),
    /// ensuring `AppState.beforeDrag` is always closed even when `.onEnded` never fires.
    @GestureState private var keyGestureIsLive = false
    /// A key drag started while typing waits for the typed value to commit first.
    @State private var typingHandoff = TypingHandoff()
    /// What the cursor or key last snapped to: the trackpad ticks when it catches a new one.
    @State private var snapped: Double?
    /// Each key's hover list, kept between redraws.
    @State private var changeCache = KeyChangeCache()
    /// Debounced hover task driving the viewport's floating key thumbnail preview card.
    @State private var hoverPreviewTask: Task<Void, Never>?
    /// Which `(key.id, row)` mark is currently hovered, so leaving an adjacent mark never cancels
    /// or clears the newly hovered mark's preview.
    @State private var hoveredMark: (id: Timeline.Moment.ID, row: KeyRow)?

    // MARK: Zoom

    /// How many times the visible width the whole clip is drawn: 1 shows it all. Kept by the
    /// strip, whose −, + and Fit buttons change it; a pinch here does too. A viewing choice, not
    /// saved; local view state rather than `AppState`, since a pinch changes it at gesture rate.
    @Binding var zoom: CGFloat
    /// Where the zoomed ruler is scrolled to, and its offset as last reported.
    @State private var scrollPosition = ScrollPosition(edge: .leading)
    @State private var scrollX: CGFloat = 0
    /// The zoom when the pinch began, and the point it is centred on (from the ruler's left
    /// edge as seen); nil between pinches.
    @State private var pinch: (zoom: CGFloat, anchor: CGFloat)?

    /// The most a zoom can show: 1000 points a second, where two keys at the closest they may be
    /// (`Timeline.minimumGap`, 0.02 s) are 20 points apart.
    static let mostPointsPerSecond: CGFloat = 1000

    /// `zoom` kept between 1 (the whole clip) and the zoom that gives `mostPointsPerSecond`.
    static func clamped(_ zoom: CGFloat, width: CGFloat, length: Double) -> CGFloat {
        guard width > 2 * inset else { return 1 }
        let most = max(1, (length * mostPointsPerSecond + 2 * inset) / width)
        return zoom.clamped(to: 1...most)
    }

    /// The zoom after one press of a zoom button (or the control channel's `zoom`): each step
    /// halves or doubles how many seconds show; Fit shows the whole clip.
    static func zoom(after step: RulerZoomStep, from zoom: CGFloat, width: CGFloat, length: Double) -> CGFloat {
        let current = clamped(zoom, width: width, length: length)
        switch step {
        case .zoomIn: return clamped(current * 2, width: width, length: length)
        case .zoomOut: return max(1, current / 2)
        case .fit: return 1
        }
    }

    /// The scroll offset that keeps the time at `anchor` (points from the ruler's left edge as
    /// seen) where it is when the clip's drawn width goes from `oldWidth` to `newWidth`.
    static func offset(keeping anchor: CGFloat, at oldOffset: CGFloat, from oldWidth: CGFloat,
                       to newWidth: CGFloat, visible: CGFloat) -> CGFloat {
        let ratio = (newWidth - 2 * inset) / max(1, oldWidth - 2 * inset)
        let offset = inset + (oldOffset + anchor - inset) * ratio - anchor
        return offset.clamped(to: 0...max(0, newWidth - visible))
    }

    /// After a zoom: the pinch's point stays put; for a button, the cursor if it is in view, else
    /// the middle.
    private func rescroll(fromWidth old: CGFloat, toWidth new: CGFloat, visible: CGFloat) {
        let cursor = Scale(width: old, length: state.timeline.length).x(state.time(at: .now)) - scrollX
        let anchor = pinch?.anchor ?? ((0...visible).contains(cursor) ? cursor : visible / 2)
        scrollPosition.scrollTo(x: Self.offset(keeping: anchor, at: scrollX, from: old, to: new, visible: visible))
    }

    /// A cursor moved out of view (Next Key, a typed time) brings the ruler with it; not while a
    /// key is dragged, which would jump the ruler away from under the mouse.
    private func keepInView(_ x: CGFloat, visible: CGFloat) {
        guard keyDrag == nil, x < scrollX || x > scrollX + visible else { return }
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
    private func followWhilePlaying(_ scale: Scale, visible: CGFloat) async {
        guard state.isPlaying, scale.width > visible else { return }
        while !Task.isCancelled {
            let x = scale.x(state.time(at: .now))
            if x < scrollX || x > scrollX + visible - Self.inset {
                scrollPosition.scrollTo(x: max(0, x - 2 * Self.inset))
            }
            try? await Task.sleep(for: .milliseconds(250))
        }
    }

    /// Pinching zooms about the point between the fingers.
    private func pinch(visible: CGFloat) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                // Once, at the start: the ruler scrolls under the fingers as it zooms.
                if pinch == nil {
                    pinch = (Self.clamped(zoom, width: visible, length: state.timeline.length), value.startLocation.x - scrollX)
                }
                zoom = Self.clamped(pinch!.zoom * value.magnification, width: visible, length: state.timeline.length)
            }
            .onEnded { _ in pinch = nil }
    }

    var body: some View {
        GeometryReader { geometry in
            let visible = geometry.size.width
            let scale = Scale(width: visible * Self.clamped(zoom, width: visible, length: state.timeline.length),
                              length: state.timeline.length)
            // Each row's keys, worked out once per redraw, and the times a key's menu asks about
            // (whether it can be duplicated): asked of the timeline per mark, they were a fifth
            // of the main thread's time while a number on a key was dragged (step 68b-2).
            // One timeline for the lists and for the menus that index them: a menu built later
            // against a newer timeline would index a list that has lost a key.
            let timeline = state.timeline
            let rowKeys = rows.map { timeline.moments(in: $0.tracks) }
            let rowTimes = rowKeys.map { $0.map(\.time) }
            let allTimes = timeline.moments(in: Track.Name.allCases, comparingKeys: false).map(\.time)
            ScrollView(.horizontal) {
                ZStack(alignment: .topLeading) {
                    ticks(scale, rowKeys: rowKeys, from: scrollX, width: visible)
                    scrubArea(scale)
                    let selected = state.keyAtCursor?.id, selectedRow = state.selectedKeyRow
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        ForEach(Array(rowKeys[index].enumerated()), id: \.element.id) { place, key in
                            keyMark(key, row: row, index: index, scale, visible: visible,
                                    isSelected: row == selectedRow && key.id == selected,
                                    menu: KeyMenuFacts(timeline: timeline, place: place, rowTimes: rowTimes[index], allTimes: allTimes))
                        }
                    }
                    cursor(scale)
                }
                .frame(width: scale.width, height: Self.height(rows: rows.count), alignment: .topLeading)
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
            .task(id: Follow(isPlaying: state.isPlaying, width: scale.width, visible: visible)) {
                await followWhilePlaying(scale, visible: visible)
            }
            .sensoryFeedback(.alignment, trigger: snapped) { _, new in new != nil }
        }
        .onChange(of: keyGestureIsLive) { _, live in
            if !live { endKeyDrag() }
        }
        .frame(height: Self.height(rows: rows.count))
        // The strip closing mid-drag gets no end of the gesture either (see `keyMark`).
        .onDisappear {
            clearHoverPreview()
            endKeyDrag()
        }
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

        /// Seconds between labelled ticks: the smallest of 0.02, 0.05, 0.1, 0.25, 0.5, 1, 2, 5,
        /// 10 … that leaves at least 44 points between labels.
        var labelStep: Double {
            let steps = [0.02, 0.05, 0.1, 0.25, 0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 1800]
            return steps.first { $0 * pointsPerSecond >= 44 } ?? 3600
        }
    }

    // MARK: Drawing

    /// Only the part in view (`width` points from `left`), plus a margin: zoomed in, the whole
    /// ruler can be tens of thousands of points wide, too big to draw at once.
    private func ticks(_ scale: Scale, rowKeys: [[Timeline.Moment]], from left: CGFloat, width: CGFloat) -> some View {
        let left = max(0, min(left, scale.width - width) - Self.inset)
        let width = min(width + 2 * Self.inset, scale.width - left)
        return Canvas { context, size in
            context.translateBy(x: -left, y: 0)
            let step = scale.labelStep
            let minor = step / (step >= 1 && step.truncatingRemainder(dividingBy: 5) == 0 ? 5 : 2)
            let first = max(0, Int((scale.time(left) / minor).rounded(.down)) - 1)
            let last = scale.time(left + width)
            var index = first
            var time = Double(index) * minor
            while time <= last + 1e-9 {
                let x = scale.x(time)
                let isLabel = abs((time / step).rounded() * step - time) < 1e-6
                var line = Path()
                line.move(to: CGPoint(x: x, y: isLabel ? 14 : 17))
                line.addLine(to: CGPoint(x: x, y: Self.rulerHeight))
                context.stroke(line, with: .color(.secondary.opacity(isLabel ? 0.8 : 0.4)), lineWidth: 1)
                if isLabel {
                    context.draw(Text(Self.label(time)).font(.system(size: 9)).foregroundStyle(.secondary),
                                 at: CGPoint(x: x, y: 6), anchor: time == 0 ? .leading : .center)
                }
                index += 1
                time = Double(index) * minor
            }
            // The line each row's keys sit on; a row with no keys is dimmed.
            for index in rows.indices {
                let isEmpty = rowKeys[index].isEmpty
                var line = Path()
                line.move(to: CGPoint(x: max(scale.x(0), left), y: Self.rowY(index)))
                line.addLine(to: CGPoint(x: min(scale.x(scale.length), left + width), y: Self.rowY(index)))
                context.stroke(line, with: .color(.secondary.opacity(isEmpty ? 0.15 : 0.35)), lineWidth: 1)
            }
        }
        .frame(width: width, height: Self.height(rows: rows.count))
        .offset(x: left)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// "0", "2.5", "1:30": seconds, or minutes and seconds past a minute.
    static func label(_ time: Double) -> String {
        guard time >= 60 else { return time.formatted(.number.precision(.fractionLength(0...2))) }
        let seconds = Int(time.rounded())
        return "\(seconds / 60):\((seconds % 60).formatted(.number.precision(.integerLength(2))))"
    }

    /// The cursor. While playing it follows the clock, drawn by a layer that moves with the screen's
    /// refresh (`ClockLayerView`), so SwiftUI doesn't lay out the window every frame.
    private func cursor(_ scale: Scale) -> some View {
        PlaybackCursor(x: scale.x, time: state.currentTime, isPlaying: state.isPlaying,
                       playingTime: { [state] in state.time(at: .now) })
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// What a key's menu needs beside the key: the timeline the strip was drawn from, the key's
    /// place among its row's moments there, their times and every track's, made once per redraw
    /// (`body`). The menu asks this timeline, not `state.timeline`: `place` is only good in it.
    private struct KeyMenuFacts {
        let timeline: Timeline
        let place: Int
        let rowTimes: [Double]
        let allTimes: [Double]
    }

    private func keyMark(_ key: Timeline.Moment, row: KeyRow, index: Int, _ scale: Scale, visible: CGFloat, isSelected: Bool,
                         menu: KeyMenuFacts) -> some View {
        let colour = isSelected ? Color.accentColor : Color.primary.opacity(0.75)
        return keyMarkShape(key, colour: colour)
            .frame(width: Self.keySize, height: Self.keySize)
            .frame(width: Self.hitSize, height: Self.hitSize)
            .contentShape(.rect)
            .help(tooltip(key, row: row))
            .onHover { hovering in
                updateHoverPreview(hovering: hovering, key: key, row: row, scale: scale, visible: visible)
            }
            .gesture(drag(key, row: row, scale))
            .contextMenu { keyMenu(key, row: row, menu) }
            // A key that goes mid-drag (Delete Key or ⌘Z with the mouse still down) gets no end
            // of its gesture; without this the undo step would stay open and later edits would
            // record none (as `SliderBar` guards its own drag). Its row too: the All keys row
            // shows a moment under its first key's id, so a lane key's id can be on both rows,
            // and the All keys mark goes when the dragged key joins another track's moment.
            .onDisappear {
                if let hovered = hoveredMark, hovered.id == key.id, hovered.row == row { clearHoverPreview() }
                if let drag = keyDrag, drag.id == key.id, drag.row == row { endKeyDrag() }
            }
            .accessibilityElement()
            .accessibilityLabel("\(row.keyName) at \(Self.label(key.time)) seconds")
            .accessibilityValue(key.easing.name)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { select(key, row: row) }
            .accessibilityAdjustableAction { direction in
                let step = direction == .increment ? 0.1 : -0.1
                FileMenu.afterEditing { state.retimeKey(id: key.id, in: row, to: key.time + step) }
            }
            .accessibilityActions {
                ForEach(Timeline.Easing.allCases, id: \.self) { easing in
                    Button(easing.name) { FileMenu.afterEditing { state.setEasing(easing, ofKey: key.id, in: row) } }
                }
                Button("Duplicate Key") { FileMenu.afterEditing { state.duplicateKey(id: key.id, in: row) } }
                Button("Delete Key") { FileMenu.afterEditing { state.deleteKey(id: key.id, in: row) } }
            }
            // Offset, not `.position`: a positioned view fills the whole ruler, and so did its
            // accessibility frame (a click anywhere pressed the key).
            .offset(x: scale.x(key.time) - Self.hitSize / 2, y: Self.rowY(index) - Self.hitSize / 2)
    }

    private func updateHoverPreview(hovering: Bool, key: Timeline.Moment, row: KeyRow, scale: Scale, visible: CGFloat) {
        guard hovering else {
            if let hovered = hoveredMark, hovered.id == key.id, hovered.row == row {
                clearHoverPreview()
            }
            return
        }
        guard keyDrag == nil, !state.isPlaying, !state.isEditingDrag else {
            clearHoverPreview()
            return
        }
        hoverPreviewTask?.cancel()
        hoveredMark = (key.id, row)
        let anchorX = ((scale.x(key.time) - scrollX) / max(visible, 1)).clamped(to: 0...1)
        hoverPreviewTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled, keyDrag == nil, !state.isPlaying, !state.isEditingDrag,
                  let hovered = hoveredMark, hovered.id == key.id, hovered.row == row else { return }
            let summary = state.timeline.changeSummary(at: key.time, in: row.tracks) { [changeCache] track, before, k in
                changeCache.changes(track, before: before, key: k, deferUpdates: false)
            }
            let lines = key.changes ? summary : ["Changes nothing from the key before."] + summary
            state.timelineView.hoveredKey = TimelineViewState.HoveredKeyPreview(
                id: key.id,
                row: row,
                time: key.time,
                easing: key.easing,
                changes: key.changes,
                scene: state.document.scene(at: key.time),
                summaryLines: lines,
                anchorXFraction: anchorX
            )
        }
    }

    private func clearHoverPreview() {
        hoverPreviewTask?.cancel()
        hoverPreviewTask = nil
        hoveredMark = nil
        if state.timelineView.hoveredKey != nil { state.timelineView.hoveredKey = nil }
    }

    /// Filled, or hollow for a key that changes nothing.
    @ViewBuilder private func keyMarkShape(_ key: Timeline.Moment, colour: Color) -> some View {
        if key.changes {
            KeyMark(easing: key.easing).fill(colour)
        } else {
            KeyMark(easing: key.easing).stroke(colour, lineWidth: 1.2)
        }
    }

    /// "Camera key at 4 s · Steady: …", then what the key changes, one line each,
    /// then how to use it.
    private func tooltip(_ key: Timeline.Moment, row: KeyRow) -> String {
        // A hollow key can still list turns it adds on the way to the next.
        let deferring = state.isEditingDrag
        let summary = state.timeline.changeSummary(at: key.time, in: row.tracks) { [changeCache] track, before, key in
            changeCache.changes(track, before: before, key: key, deferUpdates: deferring)
        }
        let lines = key.changes ? summary : ["Changes nothing from the key before."] + summary
        return (["\(row.keyName) at \(Self.label(key.time)) s · \(key.easing.explanation)."] + lines
                + ["Click to select, drag to retime; right-click for easing (and turns on Camera and Shape keys)."]).joined(separator: "\n")
    }

    /// The cursor on the key, and its row selected. A lane's or track's key also opens its
    /// inspector tab, where its marked rows are; an All keys key leaves the tab alone. After a
    /// half-typed number is sent, so it lands at the old cursor.
    private func select(_ key: Timeline.Moment, row: KeyRow) {
        FileMenu.afterEditing {
            state.currentTime = key.time
            state.selectedRow = row
            let changed = state.timeline.changedPaths(at: key.time, in: row.tracks)
            if let tab = row.inspectorTab(forKeyChanging: changed) { state.workspace.inspectorTab = tab }
        }
    }

    @ViewBuilder private func keyMenu(_ key: Timeline.Moment, row: KeyRow, _ facts: KeyMenuFacts) -> some View {
        ForEach(Timeline.Easing.allCases, id: \.self) { easing in
            Toggle(easing.name, isOn: Binding(get: { key.easing == easing },
                                              set: { _ in FileMenu.afterEditing { state.setEasing(easing, ofKey: key.id, in: row) } }))
        }
        if row.takesTurns, facts.timeline.canTurn(momentAt: facts.place, in: row.tracks) {
            Divider()
            let turns = facts.timeline.turns(ofMomentAt: facts.place, in: row.tracks)
            Menu("Full Turns to Next Key") {
                // The usual counts, plus the key's own when it was typed outside them.
                ForEach(Array(Set([-2, -1, 0, 1, 2, 3, turns])).sorted(), id: \.self) { n in
                    Toggle(n == 0 ? "None" : "\(n > 0 ? "+" : "−")\(abs(n))",
                           isOn: Binding(get: { turns == n }, set: { _ in FileMenu.afterEditing { state.setTurns(n, ofKey: key.id, in: row) } }))
                }
            }
        }
        Divider()
        Button("Duplicate Key") { FileMenu.afterEditing { state.duplicateKey(id: key.id, in: row) } }
            .disabled(facts.timeline.duplicateTargetTime(forMomentAt: facts.place, among: facts.rowTimes,
                                                         allTimes: facts.allTimes) == nil)
        Button("Delete Key") { FileMenu.afterEditing { state.deleteKey(id: key.id, in: row) } }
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
                FileMenu.afterEditing { state.currentTime += direction == .increment ? 0.1 : -0.1 }
            }
    }

    /// Click or drag on the ruler: the cursor follows, snapping to keys. Each move waits for a
    /// half-typed number to be sent first, so it lands at the old cursor; the moves stay in order.
    private func scrub(_ scale: Scale) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                // Snapped now, so `snapped` is settled before `onEnded` clears it.
                let time = snap(scale.time(value.location.x), to: state.timeline.moments.map(\.time), scale)
                FileMenu.afterEditing { state.currentTime = time }
            }
            .onEnded { _ in snapped = nil }
    }

    /// Drag a key: it follows the mouse (stopping short of its neighbours), snapping to half
    /// seconds, the cursor and, on a lane or track, the other keys. A click without moving selects it.
    private func drag(_ key: Timeline.Moment, row: KeyRow, _ scale: Scale) -> some Gesture {
        // In window coordinates: the key moves under the mouse, so in its own coordinates the
        // drag would seem to shrink as it goes.
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($keyGestureIsLive) { _, live, _ in live = true }
            .onChanged { value in
                guard keyDrag != nil || abs(value.translation.width) >= 2 else { return }
                // The key moves during the drag: measure from where it was when the drag began.
                if keyDrag == nil {
                    switch typingHandoff.request(isTyping: FileMenu.isTyping) {
                    case .waitAndRelease:
                        FileMenu.afterEditing { typingHandoff.release() }
                        return
                    case .wait:
                        return
                    case .start:
                        break
                    }
                    clearHoverPreview()
                    keyDrag = (key.id, row, key.time, Timeline.isSameMoment(state.currentTime, key.time))
                    state.beginEditDrag()
                }
                let (_, _, start, movesCursor) = keyDrag!
                let wanted = (start + value.translation.width / scale.pointsPerSecond).clamped(to: 0...scale.length)
                // The two half seconds either side: the only ones that can be nearest.
                let halfBelow = (wanted * 2).rounded(.down) / 2
                var targets = [halfBelow, halfBelow + 0.5].filter { $0 <= scale.length }
                if !movesCursor { targets.append(state.currentTime) }
                if row != .allKeys {
                    targets += state.timeline.moments.map(\.time).filter { !Timeline.isSameMoment($0, start) }
                }
                if movesCursor { state.selectedRow = row }
                state.retimeKey(id: key.id, in: row, to: snap(wanted, to: targets, scale), cursorFollows: movesCursor)
            }
            .onEnded { _ in
                if keyDrag == nil { select(key, row: row) }  // a click
                endKeyDrag()
            }
    }

    /// Closes a key drag's undo step, whether its gesture ended or its key went mid-drag.
    private func endKeyDrag() {
        if keyDrag != nil { state.endEditDrag(actionName: "Move Key") }
        keyDrag = nil
        snapped = nil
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
}

/// The ruler's cursor: a line with a small triangle on top, in the accent color.
struct PlaybackCursor: NSViewRepresentable {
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
        view.addMovingLayer(line)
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
                // A narrow layer that moves, not one as wide as the ruler: zoomed in, the ruler
                // can be wider than a layer may be drawn.
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 5, y: 12))
                path.addLine(to: CGPoint(x: 5, y: height))
                path.move(to: CGPoint(x: 1, y: 11))
                path.addLine(to: CGPoint(x: 9, y: 11))
                path.addLine(to: CGPoint(x: 5, y: 16))
                path.closeSubpath()
                line.frame = CGRect(x: position - 5, y: 0, width: 10, height: height)
                line.path = path
            }
        }
        view.isRunning = isPlaying
        view.onFrame(view)
    }
}

/// One press of the ruler's zoom buttons, named as the control channel's `zoom` names it.
nonisolated enum RulerZoomStep: String, Sendable {
    case zoomIn = "in"
    case zoomOut = "out"
    case fit
}
