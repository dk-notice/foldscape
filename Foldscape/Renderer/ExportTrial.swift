import Foundation

/// The short trial render behind the export dialogs' time estimate (`ExportEstimate`): each
/// scene rendered small, through `FinalRender` itself, at the export's shape. A trial of about
/// 0.23 megapixels × 8 samples takes 5–50 ms per scene on an M4 Max, and its time per pixel
/// per sample came within about 10 % of HD and 4K renders of the same scenes (export timing a).
enum ExportTrial {
    /// Pixels in one trial picture: smaller pictures are dominated by each GPU job's fixed cost
    /// (240 × 135 measured twice the time per pixel of HD).
    static let pixels = 640.0 * 360
    static let samples = 8
    /// A render takes this much longer by the clock than its GPU time: the gaps between jobs
    /// (measured 1.04–1.10 on HD and 4K stills and a 32-frame clip, window idle).
    static let clockPerGPUSecond = 1.1

    /// The trial picture's size for a picture `aspect` wide per unit of height.
    static func size(aspect: Double) -> SIMD2<Int> {
        let height = (pixels / max(aspect, 0.01)).squareRoot()
        return SIMD2(max(Int((height * aspect).rounded()), 1), max(Int(height.rounded()), 1))
    }

    /// Average seconds per pixel per sample over `scenes` (each with its random offset),
    /// rendered at `aspect`'s shape. Measured as GPU time, not by the clock, because the
    /// window's own frames run between the trial's jobs and would count as the scene's; then
    /// scaled by `clockPerGPUSecond`. Nil with no scenes.
    static func secondsPerPixelSample(renderer: Renderer, scenes: [(SceneModel, randomOffset: Int)],
                                      aspect: Double) async throws -> Double? {
        guard !scenes.isEmpty else { return nil }
        let size = size(aspect: aspect)
        // An idle GPU runs slowly at first: without this the first trial after the window had
        // settled measured 1.7 times the time of the same trial a moment later.
        try await FinalRender(renderer: renderer, scene: scenes[0].0, width: size.x, height: size.y,
                              samples: samples, randomOffset: scenes[0].randomOffset).run()
        var total = 0.0
        for (scene, randomOffset) in scenes {
            let render = FinalRender(renderer: renderer, scene: scene, width: size.x, height: size.y,
                                     samples: samples, randomOffset: randomOffset)
            try await render.run()
            total += render.gpuSeconds
        }
        return clockPerGPUSecond * total / Double(scenes.count) / (Double(size.x * size.y) * Double(samples))
    }
}
