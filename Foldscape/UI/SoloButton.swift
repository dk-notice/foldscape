import SwiftUI

/// Hold down to see the shown light alone (step 23b, after gpucaster-mac): every other light and
/// the sky go dark in the picture while the button is held (`ViewportState.solosLight`). The scene
/// itself never changes, so nothing is undone or saved.
struct SoloButton: View {
    let state: AppState

    var body: some View {
        Button("Solo") {}
            .buttonStyle(HoldStyle { state.viewport.solosLight = $0 })
            .help("Hold down to see this light alone: the other lights and the sky go dark until you let go")
    }

    /// Looks like a small bordered button and reports when it's pressed and released. A button
    /// style's `isPressed` also goes false when a press is cancelled, so Solo can't get stuck.
    private struct HoldStyle: ButtonStyle {
        let pressed: (Bool) -> Void

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .font(.callout)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5)
                    .fill(configuration.isPressed ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary)))
                .foregroundStyle(configuration.isPressed ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .onChange(of: configuration.isPressed) { pressed(configuration.isPressed) }
                // Released by going away mid-press (a tab switch): the release never arrives.
                .onDisappear { pressed(false) }
        }
    }
}
