import SwiftUI

/// A note over the picture while it isn't simply the scene the inspector shows: "Showing mix ·
/// 40 % towards B" (step 12a), or that off a key an edit to a track with keys adds one (steps 12d, 37b), so the
/// inspector's values aren't mistaken for what's on screen and an edit doesn't surprise. Shown
/// even with the strip hidden; not while playing.
struct MixLabel: View {
    let state: AppState
    var compact = false

    var body: some View {
        if let text {
            Text(text)
                .font(.system(size: 11))
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.regularMaterial, in: .capsule)
                .overlay(Capsule().strokeBorder(.tint.opacity(0.35), lineWidth: 1))
                .allowsHitTesting(false)
        }
    }

    private var text: String? {
        if state.isPlaying { return nil }
        if !state.autoKey, state.hasUnkeyedPreview {
            let time = TimelineRuler.label(state.currentTime)
            return compact
                ? "Unkeyed at \(time) s · click Add Key"
                : "Unkeyed preview at \(time) s · click Add Key to keep"
        }
        if state.isBetweenKeys {
            let time = TimelineRuler.label(state.currentTime)
            if state.autoKey {
                return compact
                    ? "Off key · edits add key at \(time) s"
                    : "Not on a key · editing an animated part adds a key at \(time) s"
            }
            return compact
                ? "Auto-Key off · \(time) s"
                : "Auto-Key off · edits preview at \(time) s without adding keys"
        }
        let mixer = state.mixer
        guard mixer.isMixing, let b = mixer.b else { return nil }
        let percent = Int((mixer.amount * 100).rounded())
        if compact {
            return "Mix · \(percent)% → \(b.name)"
        }
        return "Showing mix · \(percent) % towards \(b.name)\(Self.weights(of: mixer)) · the inspector shows A"
    }

    /// The tracks not taking the whole mix (step 39): " · Shape stays A, Sky 50 %", or nothing.
    static func weights(of mixer: Mixer) -> String {
        // Worded from the percentage as shown, so 99.6 % isn't listed as "100 %".
        let held = Mixer.Channel.tracks.compactMap { track -> String? in
            let percent = Int((mixer.weights[track] * 100).rounded())
            return percent >= 100 ? nil : percent == 0 ? "\(track.title) stays A" : "\(track.title) \(percent) %"
        }
        return held.isEmpty ? "" : " · " + held.joined(separator: ", ")
    }
}
