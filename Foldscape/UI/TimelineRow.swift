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
            TimelineView(.animation) { context in
                HStack(spacing: 3) {
                    Text(state.time(at: context.date).formatted(.number.precision(.fractionLength(2))))
                        .monospacedDigit()
                        .frame(width: 46, alignment: .trailing)
                    Text("s").foregroundStyle(.secondary)
                }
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
