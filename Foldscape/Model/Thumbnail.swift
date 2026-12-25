import simd

/// What a small picture of a scene is asked for with (the Studio Drawer's tiles, the Variations
/// grid, pins): its size, how many samples, and which of two passes it is. The renderer's
/// `ThumbnailRenderer` draws them; the views that ask name only these.
nonisolated enum Thumbnail {
    enum Priority: Equatable {
        /// Fast initial pass so every visible tile paints immediately.
        case draft
        /// Background refinement pass that yields to any waiting `.draft` request.
        case refined
    }

    static let defaultSize = SIMD2<Int>(224, 168)
    static let draftSamples = 4
    static let defaultSamples = 16
}
