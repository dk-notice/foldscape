import SwiftUI

/// The strip under the picture (step 12c): the A↔B crossfader (step 12a, `Mixer`) on one line,
/// A ━━●━━ B, with what B holds, the amount, Keep Mix and Swap; the timeline (step 12d,
/// `TimelineRow`) on the second. View → Show/Hide Mixer and Timeline shows and hides it. Every
/// change goes through `AppState.setMixer` (or its siblings), so it can be undone. The inspector
/// keeps editing A, the current scene. Between keys and while playing the mixer rests: the
/// picture is the timeline's alone.
struct MixerStrip: View {
    let state: AppState

    var body: some View {
        VStack(spacing: 0) {
            Group {
                mixerRow
                if state.showsMixerWeights {
                    MixerWeightsRow(state: state).disabled(state.mixer.b == nil)
                }
            }
            .disabled(!state.mixerApplies)
            .help(state.mixerApplies ? "" : "The mixer works on a key: between keys and while playing the picture is the timeline's.")
            Divider().padding(.horizontal, 12)
            TimelineRow(state: state)
        }
        .background(.bar)
    }

    private var mixerRow: some View {
        HStack(spacing: 10) {
            Text("Mixer").font(.headline)
            Menu("B: \(state.mixer.b?.name ?? "Empty")") { sourceMenu }
                .fixedSize()
                .help("What B holds: the current scene, a preset, a pinned snapshot, or nothing")
            Button("Shuffle B", systemImage: "shuffle") { FileMenu.afterEditing { state.shuffleMixerB() } }
                .disabled(!state.canShuffleMixerB)
                .help("Load a different preset or pinned snapshot into B (⇧⌘B). If Mix is at 0 %, nudges it to 50 %.")
            Text("A").foregroundStyle(.secondary)
                .help("A is the current scene: what the inspector edits and Save writes.")
            Slider(value: amount, in: 0...100) { Text("Mix") } onEditingChanged: { began in
                began ? state.beginEditDrag() : state.endEditDrag(actionName: "Change Mix")
            }
            .labelsHidden()
            .controlSize(.small)
            .frame(minWidth: 120)
            .disabled(state.mixer.b == nil)
            Text("B").foregroundStyle(.secondary)
            HStack(spacing: 2) {
                NumberField(label: "Mix", value: amount, format: .number.precision(.fractionLength(0...1)))
                    .frame(width: 50)
                Text("%").foregroundStyle(.secondary)
            }
            .disabled(state.mixer.b == nil)
            Button("Keep Mix") { FileMenu.afterEditing { state.keepMix() } }
                .disabled(!state.canKeepMix)
                .help("Make the picture as it is now the current scene, with the mix back at A (⌘K).")
            Button("Swap A and B") { FileMenu.afterEditing { state.swapMixerEnds() } }
                .disabled(!state.canSwapMixerEnds)
                .help("Edit B: it becomes the current scene. The picture stays the same (⇧⌘K).")
            Toggle(isOn: Bindable(state).showsMixerWeights) {
                Label("Tracks", systemImage: "slider.horizontal.3")
            }
            .toggleStyle(.button)
            .help("Show a weight per track: take some of B's parts and keep A's others, such as B's colors on A's shape.")
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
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
            state.fillMixerB(named: "Copy of A", from: state.scene, actionName: "Put Current Scene in B")
        }
        Divider()
        presetButtons(state.builtInPresets)
        if !state.userPresets.isEmpty {
            Divider()
            presetButtons(state.userPresets)
        }
        if !state.snapshots.isEmpty {
            Divider()
            ForEach(state.snapshots) { snapshot in
                Button(snapshot.name) {
                    state.fillMixerB(named: snapshot.name, from: snapshot.scene, actionName: "Put Snapshot in B")
                }
            }
        }
        Divider()
        Button("Empty") { state.setMixer(Mixer(), actionName: "Empty B") }
            .disabled(state.mixer.b == nil)
    }

    private func presetButtons(_ presets: [Preset]) -> some View {
        ForEach(presets, id: \.name) { preset in
            Button(preset.name) {
                state.fillMixerB(named: preset.name, from: preset.scene, actionName: "Put Preset in B")
            }
        }
    }
}
