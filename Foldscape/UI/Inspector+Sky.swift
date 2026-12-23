import SwiftUI

/// The sky, the light's colors, the sun's halo (step 25a) and bounces (step 23b moved the sun to the Lights section).
/// Part of the scene, so every change is undoable (through `AppState.set`).
extension Inspector {
    var skySection: some View {
        InspectorSection(title: "Sky", isExpanded: $showsSky, reset: resetSky,
                         status: InspectorStatus.sky(state.scene.lighting),
                         marks: ["skyBrightness", "skyHorizon", "skyZenith",
                                 "separateBackground", "backgroundBrightness", "backgroundHorizon", "backgroundZenith",
                                 "emissiveMultiplier", "haloStrength", "haloSize", "bounces"]) {
            row("Mood", help: "Ready-made studio and outdoor lighting moods: each sets sun, extra lights and sky together, following the camera.") {
                VStack(alignment: .leading, spacing: 4) {
                    // Plain HStacks keep firstTextBaseline on the top row so "Mood" aligns cleanly.
                    HStack(spacing: 4) {
                        ForEach(LightingMood.all.prefix(2), id: \.name) { mood in
                            lightingMoodButton(mood, isSelected: state.scene.lighting.matches(mood))
                        }
                    }
                    HStack(spacing: 4) {
                        ForEach(LightingMood.all.dropFirst(2), id: \.name) { mood in
                            lightingMoodButton(mood, isSelected: state.scene.lighting.matches(mood))
                        }
                    }
                }
            }
            row("Colors", help: "Quick color tints: each sets the sun's and the sky's colors together while keeping light directions and sky brightness.") {
                HStack(spacing: 4) {
                    lightColoursButton("Warm", .warm)
                    lightColoursButton("Neutral", .neutral)
                    lightColoursButton("Cool", .cool)
                }
            }
            numberRow("Sky brightness", \.lighting.skyBrightness, range: Lighting.skyBrightnessRange, bar: .skyBrightness,
                      help: "How bright the sky is. The sky lights the scene too, filling in the shadows; 0 leaves only the lights, against black.")
                .marked("skyBrightness")
            row("Sky", help: Self.skyHelp) {
                HStack(spacing: 6) {
                    colourSwatch("Sky Horizon", \.lighting.skyHorizon, range: Lighting.colourRange,
                                 help: "Horizon: the sky's color low down. " + Self.skyHelp)
                    colourSwatch("Sky Zenith", \.lighting.skyZenith, range: Lighting.colourRange,
                                 help: "Zenith: the sky's color overhead. " + Self.skyHelp)
                }
            }
            .marked("skyHorizon", "skyZenith")
            toggleRow("Separate backdrop", isOn: state.scene.lighting.separateBackground,
                      help: "Use a separate backdrop color and brightness behind the shape while keeping the sky's light on the surface and reflections.") {
                state.set(\.lighting.separateBackground, to: $0,
                          actionName: $0 ? "Use Separate Backdrop" : "Match Backdrop to Sky")
            }
            .marked("separateBackground")
            if state.scene.lighting.separateBackground || state.filtersInspector {
                numberRow("Backdrop brightness", \.lighting.backgroundBrightness,
                          range: Lighting.skyBrightnessRange, bar: .skyBrightness,
                          actionName: "Change Backdrop Brightness",
                          help: "How bright the visible backdrop behind the shape is. 0 is pure black; does not change how the sky lights the shape.")
                    .marked("backgroundBrightness")
                row("Backdrop", help: Self.backdropHelp) {
                    HStack(spacing: 6) {
                        colourSwatch("Backdrop Horizon", \.lighting.backgroundHorizon, range: Lighting.colourRange,
                                     help: "Horizon: the visible backdrop's color low down. " + Self.backdropHelp)
                        colourSwatch("Backdrop Zenith", \.lighting.backgroundZenith, range: Lighting.colourRange,
                                     help: "Zenith: the visible backdrop's color overhead. " + Self.backdropHelp)
                    }
                }
                .marked("backgroundHorizon", "backgroundZenith")
            }
            numberRow("Emissive multiplier", \.lighting.emissiveMultiplier,
                      range: Lighting.emissiveMultiplierRange, bar: .emissiveMultiplier,
                      actionName: "Change Emissive Multiplier",
                      help: "Master scale for all glowing surfaces (color stops, Emission driver, and Cut Face). 1 is as set; 0 mutes all surface emission.")
                .marked("emissiveMultiplier")
            numberRow("Halo", \.lighting.haloStrength, range: Lighting.haloStrengthRange, bar: .halo,
                      actionName: "Change Halo",
                      help: "A glow around the sun, in the sky and in fog. 0: off.")
                .marked("haloStrength")
            if state.scene.lighting.haloStrength > 0 || state.filtersInspector {
                numberRow("Halo size", \.lighting.haloSize, range: Lighting.haloSizeRange, bar: .haloSize, unit: "°",
                          actionName: "Change Halo Size",
                          help: "How far the sun's glow spreads: the angle from the sun where it is half as bright.")
                    .marked("haloSize")
            }
            row("Bounces", help: "How many surfaces light may touch on its way to the camera: 1 is direct light only, each step up adds one more bounce between surfaces. More: deep crevices and insides fill with light, but the picture takes longer to clear.") {
                ControlStepper("Bounces", value: bounces, in: Lighting.bounceRange) {
                    Text("\(state.scene.lighting.bounces)").monospacedDigit()
                }
                .accessibilityLabel("Bounces")
            }
            .marked("bounces")
        }
    }

    private static let skyHelp = "The sky's colors near the horizon and overhead. Its light takes these colors, so they tint the shadows too."
    private static let backdropHelp = "The visible backdrop's colors near the horizon and overhead. Only camera rays and fog see it; the sky above still lights the shape."

    /// The sky, halo and bounces back to their defaults; the lights stay (their own section).
    private func resetSky() {
        state.change(\.lighting, actionName: "Reset Sky") { $0 = $0.withDefaults(.sky) }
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

    private var bounces: Binding<Int> {
        sceneValue(\.lighting.bounces, actionName: "Change Bounces") { $0.clamped(to: Lighting.bounceRange) }
    }
}
