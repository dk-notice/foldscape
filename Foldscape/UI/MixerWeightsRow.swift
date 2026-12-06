import SwiftUI

/// The mixer's second line (step 39), shown by its Tracks button: one bar per track B carries,
/// how much of the mix each takes (`Mixer.Weights`). Shape at 0 % gives B's colors and light on
/// A's shape. Each drag is one undo step, like the main slider.
struct MixerWeightsRow: View {
    let state: AppState

    /// 0–100 %, straight: a weight is a share, with no part of the range that needs more room.
    private static let bar = SliderTravel(range: 0...100)

    var body: some View {
        // Four bars side by side, or two by two in a narrow window.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { bars }
            Grid(horizontalSpacing: 14, verticalSpacing: 6) {
                GridRow { bar(.shape); bar(.surface) }
                GridRow { bar(.lights); bar(.sky) }
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    @ViewBuilder private var bars: some View {
        ForEach(Mixer.Channel.tracks, id: \.self) { bar($0) }
    }

    private func bar(_ track: Track.Name) -> some View {
        SliderRow(label: track.mixerTitle, value: weight(of: track), bar: Self.bar,
                  help: "How much of the mix \(track.mixerContents) take: at 0 % they stay A's, at 100 % they follow the Mix slider.",
                  format: .number.precision(.fractionLength(0)), unit: "%") { began in
            began ? state.beginEditDrag() : state.endEditDrag(actionName: "Change \(track.mixerTitle) Weight")
        }
        .frame(minWidth: 170)
    }

    /// A track's weight as a percentage, clamped, through `setMixer` so it can be undone.
    private func weight(of track: Track.Name) -> Binding<Double> {
        Binding(get: { state.mixer.weights[track] * 100 },
                set: { newValue in
                    var mixer = state.mixer
                    mixer.weights[track] = (newValue / 100).clamped(to: Mixer.Weights.range)
                    state.setMixer(mixer, actionName: "Change \(track.mixerTitle) Weight")
                })
    }
}

extension Track.Name {
    /// On screen, for the mixer's weights and its note on the picture: the four tracks B carries.
    var mixerTitle: String {
        switch self {
        case .camera: "Camera"
        case .placement: "Placement"
        case .shape: "Shape"
        case .surface: "Surface"
        case .lights: "Lights"
        case .sky: "Sky"
        case .lens: "Lens"
        case .post: "Post"
        }
    }

    /// What the track holds, for the weight's tooltip.
    var mixerContents: String {
        switch self {
        case .shape: "the shape's fold planes, base shape and transforms"
        case .surface: "the colors and finish"
        case .lights: "the sun and extra lights"
        case .sky: "the sky, halo, fog, bounces and ground"
        default: "its settings"
        }
    }
}
