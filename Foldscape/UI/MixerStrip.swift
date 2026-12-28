import SwiftUI

/// The standalone Mixer bar under the picture: the A↔B crossfader (`Mixer`) with what B holds,
/// Shuffle B, the amount bar, Keep Mix, Swap, and optional per-track weights. View → Show/Hide
/// Mixer (`⌥⌘M`) shows and hides it independently of the Timeline. Every change goes through
/// `AppState.setMixer` (or its siblings), so it can be undone. The inspector keeps editing A.
/// Between keys and while playing the mixer rests: the picture is the timeline's alone.
struct MixerStrip: View {
    let state: AppState

    var body: some View {
        VStack(spacing: 0) {
            Group {
                mixerRow
                if state.workspace.showsMixerWeights {
                    MixerWeightsRow(state: state).disabled(state.mixer.b == nil)
                }
            }
            .disabled(!state.mixerApplies)
        }
        .background(.bar)
        .help(state.mixerApplies ? "" : "The mixer works on a key: between keys and while playing the picture is the timeline's.")
    }

    /// One line when the window is wide enough; wraps onto two tidy lines on compact widths so no
    /// control clips at 900×650.
    private var mixerRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                sourceControls
                sliderControls
                actionControls
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    sliderControls
                    tracksToggle
                }
                HStack(spacing: 8) {
                    sourceControls
                    Spacer(minLength: 0)
                    keepAndSwapButtons
                }
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder private var sourceControls: some View {
        let bName = state.mixer.b?.name ?? "Empty"
        Menu {
            sourceMenu
        } label: {
            Text("B: \(bName)")
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Fixed width keeps `ViewThatFits` from flipping between one and two lines when B's name
        // changes, which would resize the viewport and restart accumulation.
        .frame(width: 170, alignment: .leading)
        .help("What B holds (\(bName)): the current scene, a preset, a pinned snapshot, or nothing")
        Button("Shuffle B", systemImage: "shuffle") { FileMenu.afterEditing { state.shuffleMixerB() } }
            .fixedSize()
            .disabled(!state.canShuffleMixerB)
            .help("Load a different preset or pinned snapshot into B (⇧⌘B). If Mix is at 0 %, nudges it to 50 %.")
    }

    /// The amount on the app's own bar (`SliderBar`), as a crossfader: a click jumps to the
    /// pointer, Option drags finely from where it is, a double-click goes back to A. The bar
    /// carries the strip's name, "Mix".
    @ViewBuilder private var sliderControls: some View {
        Text("A").foregroundStyle(.secondary).fixedSize()
            .help("A is the current scene: what the inspector edits and Save writes.")
        SliderBar(label: "Mix", value: amount, travel: Self.amountBar,
                  valueText: "\(amount.wrappedValue.formatted(Self.amountFormat)) %",
                  defaultValue: 0,
                  onDrag: { began in
                      began ? state.beginEditDrag() : state.endEditDrag(actionName: "Change Mix")
                  })
            .frame(minWidth: 110)
            .disabled(state.mixer.b == nil)
            .help("How far the picture has moved from A towards B. Hold Option to drag finely; double-click to go back to A.")
        Text("B").foregroundStyle(.secondary).fixedSize()
        HStack(spacing: 2) {
            NumberField(label: "Mix", value: amount, format: Self.amountFormat)
                .textFieldStyle(.plain)
                .monospacedDigit()
                .frame(width: 40)
            Text("%").foregroundStyle(.secondary).fixedSize()
        }
        .disabled(state.mixer.b == nil)
    }

    /// 0–100 %, straight: every part of the way from A to B matters alike.
    private static let amountBar = SliderTravel(range: 0...100)
    private static let amountFormat = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1))

    @ViewBuilder private var actionControls: some View {
        keepAndSwapButtons
        tracksToggle
    }

    @ViewBuilder private var keepAndSwapButtons: some View {
        Button("Keep Mix") { FileMenu.afterEditing { state.keepMix() } }
            .fixedSize()
            .disabled(!state.canKeepMix)
            .help("Make the picture as it is now the current scene, with the mix back at A (⌘K).")
        Button("Swap") { FileMenu.afterEditing { state.swapMixerEnds() } }
            .fixedSize()
            .disabled(!state.canSwapMixerEnds)
            .help("Edit B: it becomes the current scene. The picture stays the same (⇧⌘K).")
            .accessibilityLabel("Swap A and B")
    }

    private var tracksToggle: some View {
        Toggle(isOn: Bindable(state.workspace).showsMixerWeights) {
            Label("Tracks", systemImage: "slider.horizontal.3")
        }
        .toggleStyle(.button)
        .fixedSize()
        .help("Show a weight per track: take some of B's parts and keep A's others, such as B's colors on A's shape.")
    }

    /// The amount as a percentage, clamped, through `setMixer` so it can be undone.
    private var amount: Binding<Double> {
        Binding(get: { state.mixer.amount * 100 },
                set: { newValue in
                    var mixer = state.mixer
                    mixer.amount = (newValue / 100).clamped(to: Mixer.amountRange)
                    state.setMixer(mixer, actionName: "Change Mix")
                })
    }

    /// What can go into B: the current scene, any preset, or nothing.
    @ViewBuilder private var sourceMenu: some View {
        Button("Current Scene") {
            FileMenu.afterEditing {
                state.pause()  // first: while playing, `scene` is still the one where Play began
                state.fillMixerB(named: "Copy of A", from: state.scene, actionName: "Put Current Scene in B")
            }
        }
        Divider()
        presetButtons(state.studio.builtInPresets)
        if !state.studio.userPresets.isEmpty {
            Divider()
            presetButtons(state.studio.userPresets)
        }
        if !state.studio.snapshots.isEmpty {
            Divider()
            ForEach(state.studio.snapshots) { snapshot in
                Button(snapshot.name) {
                    FileMenu.afterEditing {
                        state.fillMixerB(named: snapshot.name, from: snapshot.scene, actionName: "Put Snapshot in B")
                    }
                }
            }
        }
        Divider()
        Button("Empty") { FileMenu.afterEditing { state.setMixer(Mixer(), actionName: "Empty B") } }
            .disabled(state.mixer.b == nil)
    }

    private func presetButtons(_ presets: [Preset]) -> some View {
        ForEach(presets, id: \.name) { preset in
            Button(preset.name) {
                FileMenu.afterEditing {
                    state.fillMixerB(named: preset.name, from: preset.scene, actionName: "Put Preset in B")
                }
            }
        }
    }
}
