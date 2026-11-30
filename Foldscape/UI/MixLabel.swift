import SwiftUI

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
