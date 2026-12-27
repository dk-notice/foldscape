/// How the window's picture is shown, as `ViewportRenderer` pulls it at the start of a frame:
/// the viewing choices, none of them part of the scene. One value, so that a new choice is a new
/// field here and reaches the renderer and the wake-up of a paused view together
/// (`MetalViewport`): there is no second list to keep. No field has a default, so the compiler
/// stops a new one that `ViewportState.options` doesn't fill.
nonisolated struct ViewportOptions: Equatable {
    var debugView: DebugView
    /// Samples to gather before the picture counts as done (the shaded view; the others take 1).
    var sampleTarget: Int
    var denoise: Bool
    var hdr: Bool
    var previewResolution: PreviewResolution
    var previewFrameRateFloor: PreviewFrameRateFloor
    /// The gradient stop whose part of the fractal is lit up, the rest dimmed (step 70b-2); nil
    /// for the plain picture. Only the present pass reads it, so it never restarts the picture.
    var highlightedStop: Int?
}
