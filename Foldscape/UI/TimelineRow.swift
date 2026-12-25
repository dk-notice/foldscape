import SwiftUI

/// The timeline's strip under the picture (overhauled in step 57a):
/// - Top bar (fixed height): standard transport cluster (`⏮ ◀ ▶/❚❚ ▶ ⏭`), cursor time, Loop,
///   Smooth camera, Custom Camera preview override, explicit Auto-Key toggle, Quick Loops &
///   Close Loop / Stretch menu, Length, and a direct `Export Video…` button.
/// - Contextual key bar (fixed height so selecting/deselecting a key never shifts the viewport):
///   shows selected-key Time, Easing, Turns (when applicable), Duplicate, and Delete only when a
///   key is selected; otherwise shows Add Key and a quiet status hint.
/// - Full-width ruler underneath with taller rows and empty lanes hidden by default (with a `+`
///   menu on `All keys` to key any hidden lane or reveal empty lanes).
struct TimelineRow: View {
    @Bindable var state: AppState
    /// The ruler's zoom: 1 shows the whole clip. A viewing choice, not saved.
    @State private var zoom: CGFloat = 1
    /// The ruler's width, for the zoom buttons' limits.
    @State private var rulerWidth: CGFloat = 0

    /// The label column left of the ruler.
    private static let labelWidth: CGFloat = 104
    private static let topBarHeight: CGFloat = 26
    private static let contextBarHeight: CGFloat = 24

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            transportBar
                .frame(height: Self.topBarHeight)
            contextualBar
                .frame(height: Self.contextBarHeight)
            if state.timelineView.showsCurveEditor {
                TimelineCurveEditor(state: state, zoom: $zoom, rulerWidth: $rulerWidth)
            } else {
                HStack(alignment: .top, spacing: 0) {
                    labels.frame(width: Self.labelWidth, alignment: .leading)
                    TimelineRuler(state: state, rows: state.keyRows, zoom: $zoom)
                        .frame(minWidth: 200)
                        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { rulerWidth = $0 }
                }
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .onAppear { offerZoom() }
        .onDisappear { state.rulerZoom = nil }
    }

    // MARK: Top bar — Transport, Modes, Quick Loops, Length & Export

    /// Responsive single-line bar (fixed `topBarHeight` in every variant so narrowing the window
    /// never wraps onto a second line or overflows the sidebars).
    private var transportBar: some View {
        ViewThatFits(in: .horizontal) {
            transportBarRow(compact: false, iconOnly: false)
            transportBarRow(compact: true, iconOnly: false)
            transportBarRow(compact: true, iconOnly: true)
        }
    }

    private func transportBarRow(compact: Bool, iconOnly: Bool) -> some View {
        HStack(spacing: compact ? 5 : 8) {
            transportCluster
            cursorTime
            modeToggles(
                customCameraTitle: iconOnly ? nil : (compact ? "Free Cam" : "Custom Camera"),
                curvesTitle: iconOnly ? nil : "Curves"
            )
            Spacer(minLength: 2)
            autoKeyToggle(title: iconOnly ? nil : (compact ? "Auto" : "Auto-Key"))
            quickLoopsMenu(title: iconOnly ? nil : (compact ? "Loops" : "Quick Loops"))
            lengthBox(label: iconOnly ? nil : (compact ? "Len" : "Length"))
            exportVideoButton(title: iconOnly ? nil : (compact ? "Video…" : "Export Video…"))
        }
    }

    /// Standard transport cluster: Start, Previous Key, Play/Pause, Next Key, End.
    private var transportCluster: some View {
        let hasKeys = !state.timeline.isEmpty
        let playing = state.isPlaying
        return HStack(spacing: 1) {
            transportButton("backward.end.fill", label: "Go to Start",
                            help: "Jump to the start of the clip (⌥⌘←)",
                            disabled: playing) {
                FileMenu.afterEditing { state.goToStart() }
            }
            transportButton("backward.frame.fill", label: "Previous Key",
                            help: "Jump to the previous key (⌘[)",
                            disabled: !hasKeys || playing) {
                FileMenu.afterEditing { state.goToPreviousKey() }
            }
            transportButton(playing ? "pause.fill" : "play.fill",
                            label: playing ? "Pause" : "Play",
                            help: playing ? "Pause (Space)" : "Play from the cursor (Space)",
                            disabled: !state.canPlay,
                            emphasized: playing) {
                FileMenu.afterEditing { state.togglePlayback() }
            }
            transportButton("forward.frame.fill", label: "Next Key",
                            help: "Jump to the next key (⌘])",
                            disabled: !hasKeys || playing) {
                FileMenu.afterEditing { state.goToNextKey() }
            }
            transportButton("forward.end.fill", label: "Go to End",
                            help: "Jump to the end of the clip (⌥⌘→)",
                            disabled: playing) {
                FileMenu.afterEditing { state.goToEnd() }
            }
        }
        .padding(2)
        .background(.primary.opacity(0.06), in: .capsule)
        .overlay(Capsule().strokeBorder(.primary.opacity(0.10), lineWidth: 1))
    }

    private func transportButton(_ icon: String, label: String, help: String,
                                 disabled: Bool, emphasized: Bool = false,
                                 action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(emphasized ? Color.accentColor : .primary)
                .frame(width: 22, height: 18)
                .background {
                    if emphasized {
                        Capsule().fill(Color.accentColor.opacity(0.18))
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
        .help(help)
        .accessibilityLabel(label)
    }

    /// Loop, Smooth Camera, Custom Camera preview override, and Spline Curve Editor pills.
    private func modeToggles(customCameraTitle: String?, curvesTitle: String?) -> some View {
        HStack(spacing: 4) {
            barTogglePill(
                icon: "repeat",
                title: nil,
                isOn: state.loops,
                accent: .accentColor,
                label: "Loop",
                help: "Loop: start again at the end"
            ) {
                state.setLoops(!state.loops)
            }
            barTogglePill(
                icon: "point.topleft.down.to.point.bottomright.curvepath",
                title: nil,
                isOn: state.timeline.cameraPath == .smooth,
                accent: .accentColor,
                label: "Smooth Camera Path",
                help: "Smooth camera: on, the camera flows through the keys on a curve; off, it goes straight from key to key and turns at each"
            ) {
                FileMenu.afterEditing {
                    state.setCameraPath(state.timeline.cameraPath == .smooth ? .straight : .smooth)
                }
            }
            barTogglePill(
                icon: "camera.viewfinder",
                title: customCameraTitle,
                isOn: state.usesCustomCamera,
                accent: .teal,
                label: "Custom Camera",
                help: "Custom Camera: orbit, zoom, and inspect freely—even while playing—without pausing or modifying the animated Camera track. Exported videos still use the animated camera."
            ) {
                // The Camera tab's boxes change cameras with this: a half-typed number goes to its own first.
                FileMenu.afterEditing { state.setCustomCamera(!state.usesCustomCamera) }
            }
            barTogglePill(
                icon: "waveform.path",
                title: curvesTitle,
                isOn: state.timelineView.showsCurveEditor,
                accent: .accentColor,
                label: "Curves",
                help: "Spline Curve Editor: plot any animated numeric parameter over time, drag keys in 2D, and shape cubic Bézier timing handles."
            ) {
                state.timelineView.showsCurveEditor.toggle()
            }
        }
    }

    private func barTogglePill(icon: String, title: String?, isOn: Bool, accent: Color,
                               label: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .medium))
                if let title {
                    Text(title)
                        .font(.caption.weight(isOn ? .semibold : .medium))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .foregroundStyle(isOn ? .primary : .secondary)
            .padding(.horizontal, title == nil ? 6 : 8)
            .frame(height: 22)
            .background {
                Capsule().fill(isOn ? accent.opacity(0.22) : Color.primary.opacity(0.06))
            }
            .overlay {
                Capsule().strokeBorder(isOn ? accent.opacity(0.55) : Color.primary.opacity(0.10), lineWidth: 1)
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// Explicit Auto-Key indicator/toggle: glowing red dot when ON, muted when OFF.
    private func autoKeyToggle(title: String?) -> some View {
        let on = state.autoKey
        return Button {
            state.autoKey.toggle()
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(on ? Color.red : Color.secondary.opacity(0.45))
                    .frame(width: 7, height: 7)
                if let title {
                    Text(title)
                        .font(.caption.weight(on ? .semibold : .medium))
                        .foregroundStyle(on ? .primary : .secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .padding(.horizontal, title == nil ? 7 : 8)
            .frame(height: 22)
            .background {
                Capsule().fill(on ? Color.red.opacity(0.16) : Color.primary.opacity(0.06))
            }
            .overlay {
                Capsule().strokeBorder(on ? Color.red.opacity(0.45) : Color.primary.opacity(0.10), lineWidth: 1)
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help(on
              ? "Auto-Key is ON: editing an animated track between keys inserts a new key at the cursor automatically."
              : "Auto-Key is OFF: edits between keys preview at the cursor without adding keyframes until you click Add Key.")
        .accessibilityLabel("Auto-Key")
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// 1-click Quick Loops plus Close Loop and Stretch Keys to Length.
    private func quickLoopsMenu(title: String?) -> some View {
        Menu {
            Section("Quick Loops") {
                ForEach(Timeline.QuickLoop.allCases) { loop in
                    Button {
                        FileMenu.afterEditing { state.applyQuickLoop(loop) }
                    } label: {
                        Text(loop.title)
                    }
                    .disabled(!state.canApplyQuickLoop(loop))
                    .help(loop.explanation)
                }
            }
            Divider()
            Button("Close Loop (Copy Key 1 to End)") {
                FileMenu.afterEditing { state.closeLoop() }
            }
            .disabled(!state.canCloseLoop)
            Button("Stretch Keys to Length") {
                FileMenu.afterEditing { state.stretchKeysToLength() }
            }
            .disabled(!state.canStretchKeys)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 10.5, weight: .medium))
                if let title {
                    Text(title)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .padding(.horizontal, 7)
        .frame(height: 22)
        .background(.primary.opacity(0.06), in: .capsule)
        .overlay(Capsule().strokeBorder(.primary.opacity(0.10), lineWidth: 1))
        .help("Create a 1-click seamless loop (Turntable, 4D Unfold, Color Flow, A↔B Ping-Pong), close an existing loop, or stretch keys to fit the clip length.")
        .accessibilityLabel("Quick Loops")
    }

    private func lengthBox(label: String?) -> some View {
        seconds(NumberField(label: "Length", value: length, format: .number.precision(.fractionLength(0...1))),
                label: label)
            .help("How long the animation runs, in seconds")
    }

    private func exportVideoButton(title: String?) -> some View {
        let disabled = state.timeline.isEmpty || state.isRendering
        return Button {
            FileMenu.afterEditing { state.showsVideoRenderDialog = true }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "film")
                    .font(.system(size: 10.5, weight: .medium))
                if let title {
                    Text(title)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
        .disabled(disabled)
        .help(state.timeline.isEmpty
              ? "Add at least one key to export a video (⇧⌘R)"
              : "Export the animation as a movie or PNG sequence (⇧⌘R)")
        .accessibilityLabel("Export Video")
    }

    // MARK: Contextual Bar — Selected Key Controls vs. Calm Action Line

    /// Fixed-height bar showing Time / Easing / Turns / Duplicate / Delete only when a key is
    /// selected, avoiding a row of permanently greyed-out controls without shifting viewport height.
    @ViewBuilder private var contextualBar: some View {
        if let key = state.keyAtCursor, !state.isPlaying {
            selectedKeyBar(key, row: state.selectedKeyRow)
        } else {
            idleContextBar
        }
    }

    private func selectedKeyBar(_ key: Timeline.Moment, row: KeyRow) -> some View {
        ViewThatFits(in: .horizontal) {
            selectedKeyRow(key, row: row, compact: false)
            selectedKeyRow(key, row: row, compact: true)
        }
    }

    private func selectedKeyRow(_ key: Timeline.Moment, row: KeyRow, compact: Bool) -> some View {
        HStack(spacing: compact ? 5 : 8) {
            HStack(spacing: 5) {
                KeyMark(easing: key.easing)
                    .fill(Color.accentColor)
                    .frame(width: 8, height: 8)
                Text(row.keyName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.horizontal, 7)
            .frame(height: 20)
            .background(Color.accentColor.opacity(0.14), in: .capsule)

            seconds(NumberField(label: "Key time", value: keyTime(key, row: row), format: Self.secondsFormat),
                    label: compact ? nil : "Time")
                .help("This key's time; type one to move it")

            Picker("Easing", selection: Binding(get: { key.easing },
                                                set: { easing in FileMenu.afterEditing { state.setEasing(easing, ofKey: key.id, in: row) } })) {
                ForEach(Timeline.Easing.allCases, id: \.self) { easing in
                    Text(easing.name).help(easing.explanation).tag(easing)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .help("How the picture passes through this key")

            if state.timeline.hasCustomHandles(at: key.time, in: row.tracks) {
                Button {
                    FileMenu.afterEditing { state.resetCurveHandles(ofKey: key.id, in: row) }
                } label: {
                    if compact {
                        Image(systemName: "arrow.uturn.backward")
                    } else {
                        Text("Reset Handles")
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .help("Clear custom cubic Bézier handles on this key and return to its standard easing")
                .accessibilityLabel("Reset Curve Handles")
            }

            if state.canSetTurns {
                turnsBox(key, row: row)
            }

            Button {
                FileMenu.afterEditing { state.duplicateSelectedKey() }
            } label: {
                if compact {
                    Image(systemName: "plus.square.on.square")
                } else {
                    Label("Duplicate", systemImage: "plus.square.on.square")
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .disabled(!state.canDuplicateKey)
            .help("Duplicate this key to a nearby time")
            .accessibilityLabel("Duplicate Key")

            Button {
                FileMenu.afterEditing { state.deleteSelectedKey() }
            } label: {
                if compact {
                    Image(systemName: "trash")
                } else {
                    Label("Delete", systemImage: "trash")
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .help("Remove this key (⌥⌘⌫)")
            .accessibilityLabel("Delete Key")

            Spacer(minLength: 2)

            if state.hasUnkeyedPreview {
                Button("Discard") {
                    FileMenu.afterEditing { state.clearUnkeyedPreview() }
                }
                .fixedSize()
                .help("Discard unkeyed preview tweaks on unkeyed tracks at this moment")
            }

            if state.canAddKey {
                if state.hasUnkeyedPreview {
                    Button(compact ? "+ Tracks" : "Add Missing Tracks") {
                        FileMenu.afterEditing { state.addKey() }
                    }
                    .buttonStyle(.borderedProminent)
                    .fixedSize()
                    .help("Commit unkeyed preview tweaks and key the remaining tracks at this moment (⌥⌘K)")
                } else {
                    Button(compact ? "+ Tracks" : "Add Missing Tracks") {
                        FileMenu.afterEditing { state.addKey() }
                    }
                    .fixedSize()
                    .help("Key the remaining unkeyed tracks at this moment (⌥⌘K)")
                }
            }
        }
    }

    private var idleContextBar: some View {
        HStack(spacing: 8) {
            if state.hasUnkeyedPreview {
                Button("Add Key") { FileMenu.afterEditing { state.addKey() } }
                    .buttonStyle(.borderedProminent)
                    .fixedSize()
                    .disabled(!state.canAddKey)
                    .help("Commit your unkeyed preview tweaks as a key at the cursor (⌥⌘K)")
                Button("Discard") {
                    FileMenu.afterEditing { state.clearUnkeyedPreview() }
                }
                .fixedSize()
                .help("Discard unkeyed tweaks and restore the timeline's interpolated picture here")
                Text("Unkeyed preview at \(TimelineRuler.label(state.currentTime)) s — click Add Key to keep")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Button("Add Key") { FileMenu.afterEditing { state.addKey() } }
                    .fixedSize()
                    .disabled(!state.canAddKey)
                    .help("Record the scene as it is here, camera included, as a key in every lane at the cursor (⌥⌘K)")
                Text(idleHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private var idleHint: String {
        if state.isPlaying {
            return state.usesCustomCamera
                ? "Playing · Custom Camera active — orbit or zoom freely without modifying Camera keys"
                : "Playing · press Space to pause"
        }
        if state.timeline.isEmpty {
            return "Click Add Key or pick a Quick Loop to start animating"
        }
        return state.autoKey
            ? "Select a key to edit its timing, easing, or turns · Auto-Key inserts keys on edit"
            : "Select a key to edit · Auto-Key is off (edits preview here until you click Add Key)"
    }

    // MARK: Left Label Column

    /// Beside the ruler's rows: zoom controls over the seconds, `All keys` with fold chevron and
    /// `+` hidden-lanes menu, then each shown lane's and opened track's name and `+`.
    private var labels: some View {
        VStack(alignment: .leading, spacing: 0) {
            zoomButtons.frame(height: TimelineRuler.rulerHeight)
            HStack(spacing: 2) {
                Button { state.timelineView.showsLanes.toggle() } label: {
                    Image(systemName: state.timelineView.showsLanes ? "chevron.down" : "chevron.right")
                        .frame(width: 12)
                }
                .buttonStyle(.borderless)
                .help(state.timelineView.showsLanes ? "Hide the lanes" : "Show the lanes: the camera, shape, surface, light and look keys apart")
                .accessibilityLabel(state.timelineView.showsLanes ? "Hide Lanes" : "Show Lanes")
                Text("All keys")
                    .lineLimit(1)
                Spacer(minLength: 2)
                if state.timelineView.showsLanes {
                    lanesMenu
                }
            }
            .frame(height: TimelineRuler.rowHeight)
            .help("Every key: dragging one here moves every track's key at that time")
            ForEach(state.keyRows.dropFirst(), id: \.self) { row in rowLabel(row) }
        }
        .font(.callout)
    }

    /// Compact `+` menu on the `All keys` header to key any hidden empty lane or reveal all lanes.
    private var lanesMenu: some View {
        Menu {
            if !state.hiddenLanes.isEmpty {
                Section("Key a Lane at Cursor") {
                    ForEach(state.hiddenLanes, id: \.self) { lane in
                        Button("Add \(lane.title) Key") {
                            FileMenu.afterEditing { state.addKey(in: .lane(lane)) }
                        }
                        .disabled(!state.canAddKey(in: .lane(lane)))
                    }
                }
                Divider()
            }
            Toggle("Show Empty Lanes", isOn: Binding(
                get: { state.timelineView.showsEmptyLanes },
                set: { state.timelineView.showsEmptyLanes = $0 }
            ))
        } label: {
            Image(systemName: state.timelineView.showsEmptyLanes ? "line.3.horizontal.decrease.circle.fill" : "plus.circle")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .padding(.trailing, 4)
        .help("Add a key to a hidden lane, or show/hide empty lanes")
        .accessibilityLabel("Lane Visibility")
    }

    /// −, + and Fit over the labels, beside the ruler's seconds: each step halves or doubles how
    /// many seconds show; Fit shows the whole clip.
    private var zoomButtons: some View {
        let length = state.timeline.length
        let current = TimelineRuler.clamped(zoom, width: rulerWidth, length: length)
        let most = TimelineRuler.clamped(.infinity, width: rulerWidth, length: length)
        return HStack(spacing: 4) {
            Button { press(.zoomOut) } label: { Image(systemName: "minus.magnifyingglass") }
                .disabled(current <= 1)
                .help("Zoom the ruler out")
                .accessibilityLabel("Zoom Out")
            Button { press(.zoomIn) } label: { Image(systemName: "plus.magnifyingglass") }
                .disabled(current >= most)
                .help("Zoom the ruler in, for keys close together; scroll sideways or pinch to move and zoom")
                .accessibilityLabel("Zoom In")
            Button { press(.fit) } label: { Image(systemName: "arrow.left.and.right") }
                .disabled(current <= 1)
                .help("Fit the whole clip in the ruler")
                .accessibilityLabel("Zoom to Fit")
        }
        .buttonStyle(.borderless)
        .font(.system(size: 11))
    }

    private func press(_ step: RulerZoomStep) {
        zoom = TimelineRuler.zoom(after: step, from: zoom, width: rulerWidth, length: state.timeline.length)
    }

    /// The zoom is this view's own state (a pinch changes it at gesture rate), so the control
    /// channel's `zoom` reaches it through a closure, there only while the strip shows.
    private func offerZoom() {
        let zoom = $zoom, width = $rulerWidth
        state.rulerZoom = { [weak state] step in
            let length = state?.timeline.length ?? 1
            if let step {
                zoom.wrappedValue = TimelineRuler.zoom(after: step, from: zoom.wrappedValue,
                                                       width: width.wrappedValue, length: length)
            }
            return Double(TimelineRuler.clamped(zoom.wrappedValue, width: width.wrappedValue, length: length))
        }
    }

    /// A lane's or a track's label: `+` (keys only that row), its name, dimmed while it has no
    /// keys, and right-click to clear it. A lane of two tracks has the arrow that opens it; a
    /// track's label is indented under its lane's.
    private func rowLabel(_ row: KeyRow) -> some View {
        let isEmpty = row.tracks.allSatisfy { state.timeline.track($0).keys.isEmpty }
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
            .help("Key the \(row.title) \(row.kind) at the cursor: \(row.contents) as they are here")
            .accessibilityLabel(row.addKeyName)
            Text(row.title)
                .foregroundStyle(isEmpty ? .tertiary : .primary)
                .lineLimit(1)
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
        let isOpen = state.timelineView.openLanes.contains(lane)
        let names = lane.tracks.map(\.title).joined(separator: " and ")
        return Button {
            if isOpen { state.timelineView.openLanes.remove(lane) } else { state.timelineView.openLanes.insert(lane) }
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

    /// Whole turns on the way to the next key: a Camera key's orbit, a Shape key's
    /// spin about the up axis (or a Placement track's).
    private func turnsBox(_ key: Timeline.Moment, row: KeyRow) -> some View {
        let range = Double(Track.Key.turnsRange.lowerBound)...Double(Track.Key.turnsRange.upperBound)
        let turns = Binding<Double>(get: { Double(state.turnsAtCursor) },
                                    set: { value in
                                        guard value.isFinite else { return }
                                        let whole = Int(value.rounded().clamped(to: range))
                                        state.setTurns(whole, ofKey: key.id, in: row)
                                    })
        return HStack(spacing: 3) {
            Text("Turns").foregroundStyle(.secondary).fixedSize()
            NumberField(label: "Turns", value: turns, format: .number.precision(.fractionLength(0)))
                .frame(width: 30)
            Stepper("Turns", value: turns, in: range)
                .labelsHidden()
        }
        .help("Whole turns on the way to the next key: a Camera key orbits, a Shape key spins the shape about the up axis. Negative turns the other way.")
    }

    /// A number box with "s" after it, and an optional label before it.
    private func seconds(_ field: NumberField, label: String? = nil) -> some View {
        HStack(spacing: 3) {
            if let label {
                Text(label).foregroundStyle(.secondary).fixedSize()
            }
            field.frame(width: 44)
            Text("s").foregroundStyle(.secondary).fixedSize()
        }
    }

    private var length: Binding<Double> {
        Binding(get: { state.timeline.length }, set: { state.setTimelineLength($0) })
    }

    private func keyTime(_ key: Timeline.Moment, row: KeyRow) -> Binding<Double> {
        Binding(get: { key.time },
                set: { time in state.retimeKey(id: key.id, in: row, to: time) })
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
