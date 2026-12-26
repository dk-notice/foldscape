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
                            ("Shift / Right-drag", "Pan camera (or slide fractal)"),
                            ("Option-drag", "Swing the selected light in view space"),
                            ("2-finger drag", "Orbit camera (Shift pans; View → Navigation)"),
                            ("Pinch / Wheel", "Zoom toward surface (slows near edges)"),
                            ("Option-scroll", "Change field of view"),
                            ("Double-click", "Focus lens on surface"),
                            ("⌘-double-click", "Orbit around surface"),
                        ])
                        group("Inspector & Sliders", items: [
                            ("Drag bar", "Adjust setting smoothly"),
                            ("Option-drag bar", "10× finer adjustment (no jump)"),
                            ("Drag away vertically", "Fine adjustment speed"),
                            ("Click number", "Type an exact value"),
                            ("⌥⌘1 – ⌥⌘6", "Shape / Surface / Light / World / Camera / Post tabs"),
                            ("⌃⌘I", "Show or hide Inspector"),
                        ])
                    }
                    .frame(width: 260, alignment: .leading)

                    VStack(alignment: .leading, spacing: 14) {
                        group("Studio, Pins & Panels", items: [
                            ("Tab", "Clean Canvas (hide or restore panels & HUD)"),
                            ("⌥⌘B", "Show or hide Studio Drawer"),
                            ("⌥⌘V", "Open 3×3 Variations in Studio Drawer"),
                            ("⌘B", "Pin snapshot to bottom Pins strip"),
                            ("⌥⌘P", "Show or hide bottom Pins strip"),
                            ("⌥⌘M / ⌃⌘T", "Show or hide Mixer / Timeline"),
                            ("⌘K / ⇧⌘K", "Keep Mix into A / Swap A and B"),
                            ("⇧⌘B", "Shuffle Mixer B"),
                            ("⌥⌘Z", "Show or hide Undo History"),
                        ])
                        group("Camera & View", items: [
                            ("1–4 / ⌃⌘1–4", "Recall / Save Camera Slot 1–4"),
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
                            ("⌥⌘← / ⌥⌘→", "Go to Start / Go to End"),
                            ("⌘N", "New Scene (reset workspace)"),
                            ("⌘R / ⇧⌘R", "Render Final Image / Video"),
                        ])
                    }
                    .frame(width: 240, alignment: .leading)
                }
            }
            .padding(16)
        }
        .frame(width: 576, height: 472)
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
                        .frame(width: 112, alignment: .leading)
                    Text(item.1)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
