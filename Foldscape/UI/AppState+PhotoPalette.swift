/// A palette from a photo (**Color → Palette Library → From Photo…**, or a photo dropped on the
/// gradient ramp). The image is read in the background, which can take a while (a network
/// folder, a photo not yet downloaded from iCloud), and its colors belong to the scene and the
/// moment the photo was chosen for: the inspector notes a read when it starts and applies the
/// colors only if that read is still the current one.
extension AppState {
    /// Notes that a photo's read has started and returns its number. A photo chosen after it
    /// takes its place: the last one chosen wins, not the last one to finish reading. Playback
    /// stops first, as for any edit: the colors are for the moment shown now, and a clip
    /// stopped later would count as leaving it.
    func beginPhotoPaletteRead() -> Int {
        pause()
        photoPaletteRead += 1
        return photoPaletteRead
    }

    /// Whether the colors of `read` may still go into the scene: no later photo was chosen, and
    /// the scene is the one it was chosen for (no other file, preset, key or undo since).
    func isCurrentPhotoPaletteRead(_ read: Int) -> Bool {
        read == photoPaletteRead
    }

    /// Drops a read under way: its colors, when they arrive, are not applied.
    func cancelPhotoPaletteRead() {
        photoPaletteRead += 1
    }
}
