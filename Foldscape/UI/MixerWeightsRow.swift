import SwiftUI

/// The mixer's second line, shown by its Tracks button: one number tile per track B carries,
/// how much of the mix each takes (`Mixer.Weights`). Shape at 0 % gives B's colors and light on
/// A's shape. Each scrub is one undo step, like the main bar's drag.
struct MixerWeightsRow: View {
    let state: AppState

    /// 0–100 %, straight: a weight is a share, with no part of the range that needs more room.
    private static let travel = SliderTravel(range: 0...100)
    /// As wide as a tile gets: the strip spans the window, and four tiles sharing all of it
    /// would each be wider than the inspector.
    private static let widestTile = 130.0

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Mixer.Channel.tracks, id: \.self) { tile($0) }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func tile(_ track: Track.Name) -> some View {
        ScrubField(label: track.title, value: weight(of: track), travel: Self.travel,
                   help: "How much of the mix \(track.contents) take: at 0 % they stay A's, at 100 % they follow the Mix bar.",
                   format: .number.precision(.fractionLength(0)),
                   defaultValue: 100,
                   onDrag: { began in
                       began ? state.beginEditDrag() : state.endEditDrag(actionName: "Change \(track.title) Weight")
                   },
                   unit: "%")
        .frame(maxWidth: Self.widestTile)
    }

    /// A track's weight as a percentage, clamped, through `setMixer` so it can be undone.
    private func weight(of track: Track.Name) -> Binding<Double> {
        Binding(get: { state.mixer.weights[track] * 100 },
                set: { newValue in
                    var mixer = state.mixer
                    mixer.weights[track] = (newValue / 100).clamped(to: Mixer.Weights.range)
                    state.setMixer(mixer, actionName: "Change \(track.title) Weight")
                })
    }
}
