import SwiftUI

/// The timeline's line in the strip under the picture (step 12d): play, the cursor's time, the
/// ruler with its keys, then the key at the cursor (its time and easing, Delete) or Add Key, and
/// the animation's length. Key edits go through `AppState` and can be undone; the cursor is a
/// viewing choice.
struct TimelineRow: View {
    let state: AppState

    var body: some View {
        HStack(spacing: 10) {
            Text("Timeline").font(.headline)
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
            TimelineRuler(state: state)
                .frame(minWidth: 200)
            keyControls
            seconds(NumberField(label: "Length", value: length, format: .number.precision(.fractionLength(0...1))),
                    label: "Length")
                .help("How long the animation runs, in seconds")
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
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
                Text("s").foregroundStyle(.secondary)
            }
        } else {
            seconds(NumberField(label: "Time", value: currentTime, format: Self.secondsFormat))
                .help("Where the cursor is, in seconds")
        }
    }

    /// Add Key, then the key at the cursor: its time, easing and Delete. Always there (greyed out
    /// off a key), so the ruler keeps its width as the cursor moves.
    @ViewBuilder private var keyControls: some View {
        let key = state.keyAtCursor
        Button("Add Key") { FileMenu.afterEditing { state.addKey() } }
            .disabled(key != nil || state.isPlaying)
            .help("Record the scene as it is here, camera included, as a key at the cursor (⌥⌘K)")
        Group {
            seconds(NumberField(label: "Key time", value: keyTime(key), format: Self.secondsFormat), label: "Key")
                .help("This key's time; type one to move it")
            Picker("Easing", selection: Binding(get: { key?.easing ?? .steady },
                                                set: { easing in key.map { state.setEasing(easing, ofKey: $0.id) } })) {
                ForEach(Timeline.Easing.allCases, id: \.self) { easing in
                    Text(easing.name).help(easing.explanation).tag(easing)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .help("How the picture passes through this key")
            Button("Delete Key") { FileMenu.afterEditing { key.map { state.deleteKey(id: $0.id) } } }
                .help("Remove this key (⌥⌘⌫)")
        }
        .disabled(key == nil || state.isPlaying)
    }

    /// A number box with "s" after it, and a label before it when it needs one.
    private func seconds(_ field: NumberField, label: String? = nil) -> some View {
        HStack(spacing: 3) {
            if let label { Text(label).foregroundStyle(.secondary) }
            field.frame(width: 46)
            Text("s").foregroundStyle(.secondary)
        }
    }

    private var currentTime: Binding<Double> {
        Binding(get: { state.currentTime }, set: { state.currentTime = $0 })
    }

    private var length: Binding<Double> {
        Binding(get: { state.timeline.length }, set: { state.setTimelineLength($0) })
    }

    /// Off a key the box is greyed out and shows the cursor's time.
    private func keyTime(_ key: Timeline.Key?) -> Binding<Double> {
        Binding(get: { key?.time ?? state.currentTime },
                set: { time in key.map { state.retimeKey(id: $0.id, to: time) } })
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
        view.layer?.addSublayer(text)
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
