import SwiftUI

/// The strip under the picture (step 12c): the A↔B crossfader (step 12a, `Mixer`) on one line,
/// A ━━●━━ B, with what B holds, the amount, Keep Mix and Swap. View → Show/Hide Mixer shows and
/// hides it; step 12d adds the timeline as a second line. Every change goes through
/// `AppState.setMixer` (or its siblings), so it can be undone. The inspector keeps editing A,
/// the current scene.
struct MixerStrip: View {
    let state: AppState

    var body: some View {
        VStack(spacing: 0) {
            mixerRow
        }
        .background(.bar)
    }

    private var mixerRow: some View {
        HStack(spacing: 10) {
            Text("Mixer").font(.headline)
            Menu("B: \(state.mixer.b?.name ?? "Empty")") { sourceMenu }
                .fixedSize()
                .help("What B holds: the current scene, a preset, or nothing")
            Text("A").foregroundStyle(.secondary)
                .help("A is the current scene: what the inspector edits and Save writes.")
            Slider(value: amount, in: 0...100, onEditingChanged: { began in
                began ? state.beginEditDrag() : state.endEditDrag(actionName: "Change Mix")
            })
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
            Button("Keep Mix") { state.keepMix() }
                .disabled(!state.mixer.isMixing)
                .help("Make the picture as it is now the current scene, with the mix back at A (⌘K).")
            Button("Swap A and B") { state.swapMixerEnds() }
                .disabled(state.mixer.b == nil)
                .help("Edit B: it becomes the current scene. The picture stays the same (⇧⌘K).")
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

/// "Showing mix · 40 % towards B" over the picture while it isn't plain A, so the inspector's
/// values (A's) aren't mistaken for what's on screen. Shown even with the strip hidden.
struct MixLabel: View {
    let mixer: Mixer

    var body: some View {
        if mixer.isMixing, let b = mixer.b {
            Text("Showing mix · \(Int((mixer.amount * 100).rounded())) % towards \(b.name) · the inspector shows A")
                .font(.system(size: 11))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 6))
                .padding(10)
                .allowsHitTesting(false)
        }
    }
}
