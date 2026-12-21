import Foundation
import Metal
import Observation

/// A long render of one frozen scene at any size, for saving to a file (step 10; a video
/// render runs one per frame, `VideoRender`). It shares the window's `Renderer` (and its pipelines) but
/// nothing else: the window keeps drawing and the scene can keep changing while it runs.
///
/// The image is drawn in tiles, one GPU job of about `jobMilliseconds` at a time:
/// - no single job runs long enough for macOS's GPU watchdog to cancel it,
/// - the window's own frames slot in between jobs, so it stays responsive,
/// - every tile gets sample 1, then every tile sample 2, and so on, so the picture is even
///   whenever it stops (`stop()` finishes the sample under way and keeps what's done).
/// Each pixel's random numbers come from its position in the whole picture and the sample
/// number, so the result is exactly what one untiled render would give (tested).
///
/// The result is the raw sum of samples, never denoised (step 15: denoising is worse than raw
/// from ~32 samples). From 128 samples it matches the window exactly. `save` turns it into a
/// file (`FinalImage`).
@Observable
final class FinalRender {
    let scene: SceneModel
    let width: Int
    let height: Int
    /// Added to the sample number for the random numbers: 0 for a still; a video gives each
    /// frame its own (`VideoRender.randomOffset`) so the noise changes from frame to frame.
    let randomOffset: Int
    /// Where it stops unless stopped early.
    private(set) var targetSamples: Int
    /// Samples every pixel has so far.
    private(set) var samplesDone = 0
    /// True while waiting for the window to be still (`run`'s `shouldPause`).
    private(set) var isPaused = false
    /// True once `stop()` was asked for: it finishes the sample under way, then ends.
    private(set) var isStopping = false
    /// Rendering time so far, not counting pauses, for the time-left estimate.
    private(set) var renderingSeconds: Double = 0
    /// The GPU's own time so far: unlike `renderingSeconds` it leaves out the window's frames
    /// slotted in between jobs, so a trial measures the scene and not what else is drawing
    /// (`ExportTrial`).
    @ObservationIgnored private(set) var gpuSeconds: Double = 0

    /// The sum of samples once `run` has finished (32-bit float, GPU only).
    @ObservationIgnored private(set) var accumulation: MTLTexture?
    @ObservationIgnored private let renderer: Renderer
    @ObservationIgnored private let tiles: [MTLRegion]
    /// Pixel-samples per GPU job, adjusted after each job to keep it near `jobMilliseconds`.
    /// Starts at one tile (512 × 512) so heavy scenes or base Apple Silicon never trip the GPU
    /// watchdog on the first batch, then ramps up via the ×2 adaptation below.
    @ObservationIgnored private var jobPixels = Double(FinalRender.tileSide * FinalRender.tileSide)

    /// Long enough that the gaps between jobs cost little; short enough that the window's next
    /// frame never waits long behind one.
    static let jobMilliseconds = 60.0
    /// Tiles are squares this big (smaller at the right and bottom edges).
    static let tileSide = 512

    init(renderer: Renderer, scene: SceneModel, width: Int, height: Int, samples: Int,
         randomOffset: Int = 0, tileSide: Int = FinalRender.tileSide) {
        self.renderer = renderer
        self.scene = scene
        self.randomOffset = randomOffset
        self.width = max(width, 1)
        self.height = max(height, 1)
        targetSamples = max(samples, 1)
        var tiles: [MTLRegion] = []
        for y in stride(from: 0, to: self.height, by: tileSide) {
            for x in stride(from: 0, to: self.width, by: tileSide) {
                tiles.append(MTLRegionMake2D(x, y, min(tileSide, self.width - x), min(tileSide, self.height - y)))
            }
        }
        self.tiles = tiles
    }

    /// Ends after the sample under way, keeping the samples done (at least one).
    func stop() { isStopping = true }

    /// Estimated seconds left, from the time per sample so far; nil until a sample is done.
    var secondsLeft: Double? {
        guard samplesDone > 0 else { return nil }
        return renderingSeconds / Double(samplesDone) * Double(targetSamples - samplesDone)
    }

    var fractionDone: Double { Double(samplesDone) / Double(targetSamples) }

    enum RenderError: LocalizedError {
        case gpuFailed(String)
        case tooBig
        case notRendered
        var errorDescription: String? {
            switch self {
            case .gpuFailed(let reason): "The GPU stopped the render: \(reason)"
            case .tooBig: "There isn't enough GPU memory for a picture this big. Try a smaller size."
            case .notRendered: "The render hasn't finished yet."
            }
        }
    }

    /// Renders until the target or a stop (then `accumulation` holds the sum and
    /// `targetSamples` how many samples it has). Before each job it waits while `shouldPause()`
    /// is true (the window is following the mouse). Throws `CancellationError` if the task is
    /// cancelled.
    func run(shouldPause: () -> Bool = { false }) async throws {
        guard let accumulation = renderer.makeAccumulationIfPossible(width: width, height: height) else {
            throw RenderError.tooBig
        }
        let beamDepth: MTLTexture? = renderer.canUseBeamPrepass(scene: scene, debugView: .shaded,
                                                                width: width, height: height)
            ? renderer.makeBeamDepth(width: width, height: height)
            : nil
        var encodedBeam = false
        // Work comes in units of one tile for one sample, in order: all tiles of sample 0, then sample 1…
        var unit = 0
        while unit < targetSamples * tiles.count {
            try Task.checkCancellation()
            if isStopping {
                // Finish the sample under way, so every pixel has the same count.
                targetSamples = max(1, (unit + tiles.count - 1) / tiles.count)
                if unit >= targetSamples * tiles.count { break }
            }
            while shouldPause() {
                isPaused = true
                try await Task.sleep(for: .milliseconds(50))  // throws if cancelled
            }
            isPaused = false

            guard let commandBuffer = renderer.commandQueue.makeCommandBuffer() else {
                throw RenderError.gpuFailed("no command buffer")
            }
            if let beamDepth, !encodedBeam {
                renderer.encodeBeamPrepass(into: beamDepth, width: width, height: height,
                                           on: commandBuffer, scene: scene)
                encodedBeam = true
            }
            var pixels = 0.0
            let end = targetSamples * tiles.count
            repeat {
                let tile = tiles[unit % tiles.count]
                renderer.encodeSample(into: accumulation, sampleIndex: unit / tiles.count, on: commandBuffer,
                                      scene: scene, debugView: .shaded, randomOffset: randomOffset,
                                      tile: tile, beamDepth: beamDepth)
                pixels += Double(tile.size.width * tile.size.height)
                unit += 1
            } while unit < end && pixels < jobPixels

            let started = Date()
            let gpuMilliseconds = try await Self.commitAndWait(commandBuffer)
            renderingSeconds += Date().timeIntervalSince(started)
            gpuSeconds += gpuMilliseconds / 1000
            // Aim the next job at jobMilliseconds; at most double or halve at a time, so one
            // odd job doesn't swing it.
            if gpuMilliseconds > 0 {
                jobPixels = (jobPixels * (Self.jobMilliseconds / gpuMilliseconds).clamped(to: 0.5...2))
                    .clamped(to: 65_536...64_000_000)
            }
            samplesDone = unit / tiles.count
        }
        samplesDone = targetSamples
        self.accumulation = accumulation
    }

    /// Writes the finished render to `url` (after `run`).
    func save(as format: FinalRenderSettings.Format, to url: URL) async throws {
        guard let accumulation else { throw RenderError.notRendered }
        try await FinalImage.write(accumulation, samples: targetSamples, scene: scene, format: format,
                                   to: url, renderer: renderer)
    }

    /// The GPU half of `save` (after `run`): the finished picture for `format`, ready for
    /// `FinalImage.encode` on another thread. A video writes several frames this way while
    /// the next renders (`VideoRender`); nil if the render never finished.
    func present(as format: FinalRenderSettings.Format) async throws -> [FinalImage.Picture]? {
        guard let accumulation else { return nil }
        return try await FinalImage.present(accumulation, samples: targetSamples, post: scene.post, format: format,
                                            renderer: renderer)
    }

    /// Commits and waits for the GPU without blocking the main thread; returns the job's GPU time.
    private static func commitAndWait(_ commandBuffer: MTLCommandBuffer) async throws -> Double {
        let (milliseconds, error): (Double, String?) = await withCheckedContinuation { continuation in
            commandBuffer.addCompletedHandler { @Sendable buffer in
                let error = buffer.status == .error ? (buffer.error?.localizedDescription ?? "unknown error") : nil
                continuation.resume(returning: ((buffer.gpuEndTime - buffer.gpuStartTime) * 1000, error))
            }
            commandBuffer.commit()
        }
        if let error { throw RenderError.gpuFailed(error) }
        return milliseconds
    }
}
