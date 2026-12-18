import SwiftUI

/// Quick reference popover opened from the toolbar `?` button or Help → Shortcuts & Gestures (⌘/).
/// Lists mouse/trackpad gestures and keyboard shortcuts verified against the app's menus and views.
struct ShortcutsPopover: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Shortcuts & Gestures")
                    .font(.headline)

                HStack(alignment: .top, spacing: 20) {
                    VStack(alignment: .leading, spacing: 14) {
                        group("Viewport", items: [
                            ("Drag", "Orbit camera (or move light / turn fractal)"),
                            ("Shift-drag / Right-drag", "Pan camera (or slide fractal)"),
                            ("Option-drag", "Swing the selected light"),
                            ("Scroll / Pinch", "Zoom toward surface under pointer"),
                            ("Option-scroll", "Change field of view"),
                            ("Double-click", "Focus lens on surface"),
                            ("⌘-double-click", "Orbit around surface"),
                        ])
                        group("Inspector & Sliders", items: [
                            ("Drag bar", "Adjust setting smoothly"),
                            ("Option-drag bar", "10× finer adjustment (no jump)"),
                            ("Drag away vertically", "Fine adjustment speed"),
                            ("Click number", "Type an exact value"),
                            ("⌥⌘1 – ⌥⌘4", "Shape / Surface / Light / Camera tabs"),
                            ("⌃⌘I", "Show or hide Inspector"),
                        ])
                    }
                    .frame(width: 260, alignment: .leading)

                    VStack(alignment: .leading, spacing: 14) {
                        group("Studio & Mixer", items: [
                            ("⌃⌘1 – ⌃⌘3", "Explore / Edit / Animate modes"),
                            ("⌥⌘B", "Show or hide Studio Drawer"),
                            ("⌥⌘V", "Open 3×3 Variations in Studio Drawer"),
                            ("⌘B", "Pin visual snapshot to Studio → Pins"),
                            ("⌘K", "Keep Mix into A"),
                            ("⇧⌘K", "Swap Mixer A and B"),
                            ("⇧⌘B", "Shuffle Mixer B"),
                            ("⌥⌘M / ⌃⌘T", "Show or hide Mixer / Timeline"),
                        ])
                        group("Camera & View", items: [
                            ("⌘0", "Reset Camera"),
                            ("⌘9", "Frame Shape"),
                            ("⇧⌘0", "Get Out (back outside shape)"),
                            ("⌘1 – ⌘7", "Shaded and Debug views"),
                            ("⌘D", "Toggle Denoise"),
                        ])
                        group("File, Timeline & Export", items: [
                            ("Space / ⌥Space", "Play or pause timeline"),
                            ("⌥⌘K / ⌥⌘⌫", "Add Key / Delete Key"),
                            ("⌘[ / ⌘]", "Previous / Next Key"),
                            ("⌥⌘←", "Go to Start"),
                            ("⌘N", "New Scene (reset workspace)"),
                            ("⌘R / ⇧⌘R", "Render Final Image / Video"),
                        ])
                    }
                    .frame(width: 240, alignment: .leading)
                }
            }
            .padding(16)
        }
        .frame(width: 556, height: 420)
    }

    private func group(_ title: String, items: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.0)
                        .font(.caption.monospaced().weight(.medium))
                        .foregroundStyle(.primary)
                        .frame(minWidth: 108, alignment: .leading)
                    Text(item.1)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
