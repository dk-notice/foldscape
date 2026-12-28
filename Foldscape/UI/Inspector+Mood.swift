import SwiftUI

/// The Light tab's Mood section (step 71-1; its chips were Sky rows before): ready-made lighting
/// to start from. A browser, like Surface's Material: a mood writes the sun, the extra lights
/// and the sky, and the scene stores those values, not a choice, so there is nothing for a
/// Reset to clear (Undo reverses a pick). It has no settings of its own, so no marks, and it
/// goes with "only animated" on.
extension Inspector {
    var moodSection: some View {
        let lighting = state.scene.lighting
        return InspectorSection(title: "Mood", isExpanded: $showsMood,
                                status: InspectorStatus.mood(lighting)) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    ForEach(LightingMood.all.prefix(2), id: \.name) { mood in
                        lightingMoodButton(mood, isSelected: lighting.matches(mood))
                    }
                }
                HStack(spacing: 4) {
                    ForEach(LightingMood.all.dropFirst(2), id: \.name) { mood in
                        lightingMoodButton(mood, isSelected: lighting.matches(mood))
                    }
                }
                HStack(spacing: 4) {
                    lightColoursButton("Warm", .warm)
                    lightColoursButton("Neutral", .neutral)
                    lightColoursButton("Cool", .cool)
                }
                .padding(.top, 3)
            }
        }
    }

    /// Sets a full studio or outdoor lighting mood in one undo step.
    private func lightingMoodButton(_ mood: LightingMood, isSelected: Bool) -> some View {
        ControlButton(mood.name, value: isSelected ? "selected" : nil,
                      action: { FileMenu.afterEditing { state.applyLightingMood(mood) } }) {
            quickChipLabel(mood.name, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .help(mood.help)
        .accessibilityLabel(mood.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Sets the sun and sky colours in one undo step.
    private func lightColoursButton(_ name: String, _ colours: Lighting.Colours) -> some View {
        let isSelected = state.scene.lighting.colours == colours
        return ControlButton(name, value: isSelected ? "selected" : nil, action: {
            FileMenu.afterEditing { state.set(\.lighting.colours, to: colours, actionName: "\(name) Light") }
        }) {
            quickChipLabel(name, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .help("Apply \(name.lowercased()) sun and sky colors.")
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
