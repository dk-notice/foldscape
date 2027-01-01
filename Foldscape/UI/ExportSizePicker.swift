import SwiftUI

/// The Size menu of the Render Final Image and Render Video dialogs (step 75): the window's
/// sizes, the sizes of the locked shape, the destinations of other shapes, then Custom, with a
/// line between the groups (`ExportSizes`).
struct ExportSizePicker: View {
    @Binding var selection: FinalRenderSettings.Size
    let sizes: ExportSizes
    /// The window's picture in pixels, for the names of its own sizes.
    let window: SIMD2<Int>

    var body: some View {
        // A remembered size the menu no longer offers shows as the size it settles to; the
        // dialog writes that back (`settle`), so what renders is what the menu shows.
        Picker("Size", selection: Binding(get: { sizes.settled(selection) }, set: { selection = $0 })) {
            group(sizes.window)
            Divider()
            group(sizes.inShape)
            Divider()
            group(sizes.otherShapes)
            Divider()
            group([.custom])
        }
        .onAppear { settle() }
        .onChange(of: sizes) { settle() }
    }

    private func group(_ choices: [FinalRenderSettings.Size]) -> some View {
        ForEach(choices, id: \.self) { size in
            Text(size.name(window: window)).tag(size)
        }
    }

    private func settle() {
        let settled = sizes.settled(selection)
        if settled != selection { selection = settled }
    }
}
