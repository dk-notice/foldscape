import SwiftUI

/// A note over the picture while it isn't simply the scene the inspector shows: "Showing mix ·
/// 40 % towards B" (step 12a), or between keys that an edit adds a key there (step 12d), so the
/// inspector's values aren't mistaken for what's on screen and an edit doesn't surprise. Shown
/// even with the strip hidden; not while playing.
struct MixLabel: View {
    let state: AppState

    var body: some View {
        if let text {
            Text(text)
                .font(.system(size: 11))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 6))
                .padding(10)
                .allowsHitTesting(false)
        }
    }

    private var text: String? {
        if state.isPlaying { return nil }
        if state.isBetweenKeys {
            return "Between keys · an edit adds a key at \(TimelineRuler.label(state.currentTime)) s"
        }
        let mixer = state.mixer
        guard mixer.isMixing, let b = mixer.b else { return nil }
        return "Showing mix · \(Int((mixer.amount * 100).rounded())) % towards \(b.name) · the inspector shows A"
    }
}
