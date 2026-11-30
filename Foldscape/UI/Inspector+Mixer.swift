import SwiftUI

/// The crossfader (step 12a, `Mixer`): what B holds, how far the picture has moved towards it,
/// Keep Mix and Swap. Every change goes through `AppState.setMixer` (or its siblings), so it can be
/// undone. The rest of the inspector keeps editing A, the current scene.
extension Inspector {
    var mixerSection: some View {
        Section {
            LabeledContent("B") {
                Menu(state.mixer.b?.name ?? "Empty") { mixerSourceMenu }
                    .fixedSize()
            }
            SliderRow(label: "Mix",
                      value: Binding(get: { state.mixer.amount * 100 },
                                     set: { newValue in
                                         var mixer = state.mixer
                                         mixer.amount = (newValue / 100).clamped(to: Mixer.amountRange)
                                         state.setMixer(mixer, actionName: "Change Mix")
                                     }),
                      sliderRange: 0...100,
                      format: .number.precision(.fractionLength(0...1)),
                      unit: "%",
                      onDrag: drag("Change Mix"))
                .disabled(state.mixer.b == nil)
            HStack {
                Button("Keep Mix") { state.keepMix() }
                    .disabled(!state.mixer.isMixing)
                    .help("Make the picture as it is now the current scene, with the mix back at A.")
                Button("Swap A and B") { state.swapMixerEnds() }
                    .disabled(state.mixer.b == nil)
                    .help("Edit B: it becomes the current scene. The picture stays the same.")
            }
        } header: {
            Text("Mixer")
        } footer: {
            if state.mixer.isMixing {
                Text("The picture shows the mix; the settings below are A's.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    /// What can go into B: the current scene, any preset, or nothing.
    @ViewBuilder private var mixerSourceMenu: some View {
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
