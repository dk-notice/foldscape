import SwiftUI

/// The timeline's part of the strip under the picture (step 12d; lanes step 38a). A line of
/// controls: play, the cursor's time, Loop, Smooth camera, Add Key, the selected key (its time
/// and easing, Delete) and the animation's length. Under it the ruler, full width, with the All
/// keys row and the five lanes (`Lane`), each labelled on the left with a + that keys only that
/// lane; the arrow beside All keys folds the lanes away, and the arrow beside a lane of two
/// tracks opens it into a row per track, each with its own + (step 40a). Key edits go through `AppState` and can
/// be undone; the cursor, the selected key and folding are viewing choices.
struct TimelineRow: View {
    @Bindable var state: AppState
    /// The ruler's zoom (step 40a): 1 shows the whole clip. A viewing choice, not saved.
    @State private var zoom: CGFloat = 1
    /// The ruler's width, for the zoom buttons' limits.
    @State private var rulerWidth: CGFloat = 0

    /// The label column left of the ruler.
    private static let labelWidth: CGFloat = 92

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            controls
            HStack(alignment: .top, spacing: 0) {
                labels.frame(width: Self.labelWidth, alignment: .leading)
                TimelineRuler(state: state, rows: state.keyRows, zoom: $zoom)
                    .frame(minWidth: 200)
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { rulerWidth = $0 }
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }


    /// One line when the strip is wide enough; otherwise two, the key controls on the second, so
    /// nothing is cut off in a narrow window.
    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                playbackControls
                Spacer(minLength: 0)
                keyControls
                lengthBox
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 10) {
                    playbackControls
                    Spacer(minLength: 0)
                    lengthBox
                }
                HStack(spacing: 10) {
                    keyControls
                    Spacer(minLength: 0)
                }
            }
        }
    }

    @ViewBuilder private var playbackControls: some View {
            Text("Timeline").font(.headline).fixedSize()
            Button { state.togglePlayback() } label: {
                Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                    .frame(width: 14)
            }
            .disabled(!state.canPlay)
            .help(state.isPlaying ? "Pause (Space)" : "Play from the cursor (Space)")
            .accessibilityLabel(state.isPlaying ? "Pause" : "Play")
            cursorTime
            Toggle(isOn: Binding(get: { state.loops }, set: { state.setLoops($0) })) {
                Image(systemName: "repeat")
            }
            .toggleStyle(.button)
            .help("Loop: start again at the end")
            .accessibilityLabel("Loop")
            Toggle(isOn: Binding(get: { state.timeline.cameraPath == .smooth },
                                 set: { state.setCameraPath($0 ? .smooth : .straight) })) {
                Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
            }
            .toggleStyle(.button)
            .help("Smooth camera: on, the camera flows through the keys on a curve; off, it goes straight from key to key and turns at each")
            .accessibilityLabel("Smooth Camera Path")
    }

    private var lengthBox: some View {
        seconds(NumberField(label: "Length", value: length, format: .number.precision(.fractionLength(0...1))),
                label: "Length")
            .help("How long the animation runs, in seconds")
    }

    /// Beside the ruler's rows: a blank over the seconds, All keys with the arrow that folds the
    /// lanes, then each lane's and opened track's name and +.
    private var labels: some View {
        VStack(alignment: .leading, spacing: 0) {
            zoomButtons.frame(height: TimelineRuler.rulerHeight)
            HStack(spacing: 2) {
                Button { state.showsLanes.toggle() } label: {
                    Image(systemName: state.showsLanes ? "chevron.down" : "chevron.right")
                        .frame(width: 12)
                }
                .buttonStyle(.borderless)
                .help(state.showsLanes ? "Hide the lanes" : "Show the lanes: the camera, shape, surface, light and look keys apart")
                .accessibilityLabel(state.showsLanes ? "Hide Lanes" : "Show Lanes")
                Text("All keys")
            }
            .frame(height: TimelineRuler.rowHeight)
            .help("Every key: dragging one here moves every track's key at that time")
            ForEach(state.keyRows.dropFirst(), id: \.self) { row in rowLabel(row) }
        }
        .font(.callout)
    }

    /// −, + and Fit over the labels, beside the ruler's seconds: each step halves or doubles how
    /// many seconds show; Fit shows the whole clip.
    private var zoomButtons: some View {
        let length = state.timeline.length
        let current = TimelineRuler.clamped(zoom, width: rulerWidth, length: length)
        let most = TimelineRuler.clamped(.infinity, width: rulerWidth, length: length)
        return HStack(spacing: 4) {
            Button { zoom = max(1, current / 2) } label: { Image(systemName: "minus.magnifyingglass") }
                .disabled(current <= 1)
                .help("Zoom the ruler out")
                .accessibilityLabel("Zoom Out")
            Button { zoom = min(most, current * 2) } label: { Image(systemName: "plus.magnifyingglass") }
                .disabled(current >= most)
                .help("Zoom the ruler in, for keys close together; scroll sideways or pinch to move and zoom")
                .accessibilityLabel("Zoom In")
            Button { zoom = 1 } label: { Image(systemName: "arrow.left.and.right") }
                .disabled(current <= 1)
                .help("Fit the whole clip in the ruler")
                .accessibilityLabel("Zoom to Fit")
        }
        .buttonStyle(.borderless)
        .font(.system(size: 11))
    }

    /// A lane's or a track's label: + (keys only that row), its name, dimmed while it has no
    /// keys, and right-click to clear it. A lane of two tracks has the arrow that opens it; a
    /// track's label is indented under its lane's.
    private func rowLabel(_ row: KeyRow) -> some View {
        let isEmpty = state.timeline.moments(in: row.tracks).isEmpty
        let kind = if case .track = row { "track" } else { "lane" }
        return HStack(spacing: 2) {
            switch row {
            case .lane(let lane) where lane.opens: openArrow(lane)
            case .track: Color.clear.frame(width: 14, height: 1)
            default: Color.clear.frame(width: 12, height: 1)
            }
            Button { FileMenu.afterEditing { state.addKey(in: row) } } label: {
                Image(systemName: "plus").frame(width: 12)
            }
            .buttonStyle(.borderless)
            .disabled(!state.canAddKey(in: row))
            .help("Key the \(row.title) \(kind) at the cursor: \(row.contents) as they are here")
            .accessibilityLabel(row.addKeyName)
            Text(row.title)
                .foregroundStyle(isEmpty ? .tertiary : .primary)
                .help("\(row.title) keys: \(row.contents)")
        }
        .frame(height: TimelineRuler.rowHeight)
        .contextMenu {
            Button(row.clearName) { FileMenu.afterEditing { state.clear(row) } }
                .disabled(isEmpty || state.isPlaying)
        }
    }

    /// Opens a lane of two tracks into a row per track, or closes it.
    private func openArrow(_ lane: Lane) -> some View {
        let isOpen = state.openLanes.contains(lane)
        let names = lane.tracks.map(\.title).joined(separator: " and ")
        return Button {
            if isOpen { state.openLanes.remove(lane) } else { state.openLanes.insert(lane) }
        } label: {
            Image(systemName: isOpen ? "chevron.down" : "chevron.right").frame(width: 12)
        }
        .buttonStyle(.borderless)
        .help(isOpen ? "Close the \(lane.title) lane" : "Open the \(lane.title) lane: \(names) keys apart")
        .accessibilityLabel(isOpen ? "Close \(lane.title) Lane" : "Open \(lane.title) Lane")
    }

    static let secondsFormat = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2))

    /// A box for the cursor's time; while playing, the clock's time instead.
    @ViewBuilder private var cursorTime: some View {
        if state.isPlaying {
            HStack(spacing: 3) {
                // Follows the clock with the screen's refresh, outside SwiftUI (`ClockLayerView`).
                PlaybackTime(time: { [state] in state.time(at: .now) })
                    .frame(width: 46, height: 16)
                    .accessibilityHidden(true)
                Text("s").foregroundStyle(.secondary).fixedSize()
            }
        } else {
            seconds(NumberField(label: "Time", value: $state.currentTime, format: Self.secondsFormat))
                .help("Where the cursor is, in seconds")
        }
    }

    /// Add Key, then the selected key (`AppState.keyAtCursor`): its time, easing and Delete,
    /// acting on its lane's tracks when a lane's key is selected. Always there (greyed out off a
    /// key), so the line keeps its layout as the cursor moves.
    @ViewBuilder private var keyControls: some View {
        let key = state.keyAtCursor, row = state.selectedKeyRow
        Button("Add Key") { FileMenu.afterEditing { state.addKey() } }
            .fixedSize()
            .disabled(!state.canAddKey)
            .help("Record the scene as it is here, camera included, as a key in every lane at the cursor (⌥⌘K)")
        Group {
            seconds(NumberField(label: "Key time", value: keyTime(key, row: row), format: Self.secondsFormat),
                    label: row == .allKeys ? "Key" : row.keyName, labelWidth: 84)
                .help("This key's time; type one to move it")
            Picker("Easing", selection: Binding(get: { key?.easing ?? .steady },
                                                set: { easing in key.map { state.setEasing(easing, ofKey: $0.id, in: row) } })) {
                ForEach(Timeline.Easing.allCases, id: \.self) { easing in
                    Text(easing.name).help(easing.explanation).tag(easing)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .help("How the picture passes through this key")
            turnsBox(key, row: row)
            Button("Delete Key") { FileMenu.afterEditing { state.deleteSelectedKey() } }
                .fixedSize()
                .help("Remove this key (⌥⌘⌫)")
        }
        .disabled(!state.canDeleteKey)
    }

    /// Whole turns on the way to the next key (step 38d): a Camera key's orbit, a Shape key's
    /// spin about the up axis (or a Placement track's). Greyed out on All keys, on other rows and
    /// on a row's last key.
    private func turnsBox(_ key: Timeline.Moment?, row: KeyRow) -> some View {
        let turns = Binding<Double>(get: { Double(state.turnsAtCursor) },
                                    set: { value in
                                        guard let key, value.isFinite else { return }
                                        let whole = Int(value.rounded().clamped(to: Double(Track.Key.turnsRange.lowerBound)...Double(Track.Key.turnsRange.upperBound)))
                                        state.setTurns(whole, ofKey: key.id, in: row)
                                    })
        return HStack(spacing: 3) {
            Text("Turns").foregroundStyle(.secondary).fixedSize()
            NumberField(label: "Turns", value: turns, format: .number.precision(.fractionLength(0)))
                .frame(width: 30)
            Stepper("Turns", value: turns, in: Double(Track.Key.turnsRange.lowerBound)...Double(Track.Key.turnsRange.upperBound))
                .labelsHidden()
        }
        .disabled(!state.canSetTurns)
        .help("Whole turns on the way to the next key: a Camera key orbits, a Shape key spins the shape about the up axis. Negative turns the other way. Select a Camera or Shape lane's key, or a Placement track's, that has a key after it")
    }

    /// A number box with "s" after it, and a label before it when it needs one.
    /// `labelWidth` keeps a label that changes (the selected key's row) from changing the line's
    /// width, which could switch the controls between one line and two mid-click.
    private func seconds(_ field: NumberField, label: String? = nil, labelWidth: CGFloat? = nil) -> some View {
        HStack(spacing: 3) {
            if let label {
                Text(label).foregroundStyle(.secondary).fixedSize()
                    .frame(width: labelWidth, alignment: .trailing)
            }
            field.frame(width: 46)
            Text("s").foregroundStyle(.secondary).fixedSize()
        }
    }

    private var length: Binding<Double> {
        Binding(get: { state.timeline.length }, set: { state.setTimelineLength($0) })
    }

    /// Off a key the box is greyed out and shows the cursor's time.
    private func keyTime(_ key: Timeline.Moment?, row: KeyRow) -> Binding<Double> {
        Binding(get: { key?.time ?? state.currentTime },
                set: { time in key.map { state.retimeKey(id: $0.id, in: row, to: time) } })
    }
}

/// The time while playing, "12.34", right-aligned in the label color.
private struct PlaybackTime: NSViewRepresentable {
    let time: () -> Double

    func makeNSView(context: Context) -> ClockLayerView {
        let view = ClockLayerView()
        let text = CATextLayer()
        text.alignmentMode = .right
        text.font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        text.fontSize = NSFont.systemFontSize
        view.addMovingLayer(text)
        view.isRunning = true
        return view
    }

    func updateNSView(_ view: ClockLayerView, context: Context) {
        let time = self.time
        view.onFrame = { view in
            guard let text = view.layer?.sublayers?.first as? CATextLayer else { return }
            let string = time().formatted(.number.precision(.fractionLength(2)))
            let lineHeight = ceil(NSFont.systemFontSize * 1.25)
            view.updateLayers {
                text.foregroundColor = NSColor.labelColor.cgColor
                text.contentsScale = view.window?.backingScaleFactor ?? 2
                text.frame = CGRect(x: 0, y: (view.bounds.height - lineHeight) / 2,
                                    width: view.bounds.width, height: lineHeight)
                if text.string as? String != string { text.string = string }
            }
        }
        view.onFrame(view)
    }
}
