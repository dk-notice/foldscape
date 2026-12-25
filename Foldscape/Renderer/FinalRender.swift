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
    /// Whether converged 8×8 blocks stop early while noisy crevices, metals and DOF edges run
    /// up to `targetSamples` (step 62). Off keeps the exact uniform-sample path bit-for-bit.
    let adaptiveSampling: Bool
    @ObservationIgnored private let adaptiveNoiseThreshold: Float
    /// Where it stops unless stopped early.
    private(set) var targetSamples: Int
    /// Samples every active pixel has completed so far.
    private(set) var samplesDone = 0
    /// True while waiting for the window to be still (`run`'s `shouldPause`).
    private(set) var isPaused = false
    /// True once `stop()` was asked for: it finishes the sample under way, then ends.
    private(set) var isStopping = false
    /// Rendering time so far, not counting pauses, for the time-left estimate.
    private(set) var renderingSeconds: Double = 0
    /// Fraction of 8×8 blocks still active (1.0 when non-adaptive or before the first check).
    private(set) var activeBlockFraction: Double = 1.0
    /// Cumulative active-block-weighted samples completed, for smooth time-left estimates.
    @ObservationIgnored private var weightedSamplesDone: Double = 0
    /// Average samples per pixel actually traced across the finished image (for tests & benchmarks).
    @ObservationIgnored private(set) var averageSamplesPerPixel: Double = 0
    /// The GPU's own time so far: unlike `renderingSeconds` it leaves out the window's frames
    /// slotted in between jobs, so a trial measures the scene and not what else is drawing
    /// (`ExportTrial`).
    @ObservationIgnored private(set) var gpuSeconds: Double = 0

    /// The sum of samples once `run` has finished (32-bit float, GPU only). For adaptive renders,
    /// `normalizeAdaptiveAccumulation` divides each pixel by its block's sample count before `run`
    /// completes so `presentSampleCount` is 1 and `Present.metal` needs no changes.
    @ObservationIgnored private(set) var accumulation: MTLTexture?
    @ObservationIgnored private var presentSampleCount = 1
    @ObservationIgnored private let renderer: Renderer
    @ObservationIgnored private let tiles: [MTLRegion]
    @ObservationIgnored private let tileSide: Int
    @ObservationIgnored private let tilesWide: Int
    /// Pixel-samples per GPU job, adjusted after each job to keep it near `jobMilliseconds`.
    /// Starts at one tile (512 × 512) so heavy scenes or base Apple Silicon never trip the GPU
    /// watchdog on the first batch, then ramps up via the ×2 adaptation below.
    @ObservationIgnored private var jobPixels = Double(FinalRender.tileSide * FinalRender.tileSide)

    /// Long enough that the gaps between jobs cost little; short enough that the window's next
    /// frame never waits long behind one.
    static let jobMilliseconds = 60.0
    /// Tiles are squares this big (smaller at the right and bottom edges).
    static let tileSide = 512
    /// Minimum samples before the first adaptive convergence check (exact 4×4 Sobol prefix).
    static let adaptiveMinSamples = FinalRenderSettings.adaptiveMinSamples
    /// Interval in samples between adaptive convergence checks.
    static let adaptiveCheckInterval = 16
    /// Perceptual standard-error ceiling for freezing an 8×8 block (tuned on 6 scenes, step 62).
    static let adaptiveNoiseThreshold: Float = 0.018

    init(renderer: Renderer, scene: SceneModel, width: Int, height: Int, samples: Int,
         randomOffset: Int = 0, tileSide: Int = FinalRender.tileSide, adaptiveSampling: Bool = false,
         adaptiveNoiseThreshold: Float = FinalRender.adaptiveNoiseThreshold) {
        self.renderer = renderer
        self.scene = scene
        self.randomOffset = randomOffset
        self.adaptiveSampling = adaptiveSampling
        self.adaptiveNoiseThreshold = adaptiveNoiseThreshold
        self.width = max(width, 1)
        self.height = max(height, 1)
        self.tileSide = max(tileSide, 1)
        targetSamples = max(samples, 1)
        var tiles: [MTLRegion] = []
        var wide = 0
        for y in stride(from: 0, to: self.height, by: self.tileSide) {
            var rowCount = 0
            for x in stride(from: 0, to: self.width, by: self.tileSide) {
                tiles.append(MTLRegionMake2D(x, y, min(self.tileSide, self.width - x), min(self.tileSide, self.height - y)))
                rowCount += 1
            }
            if wide == 0 { wide = rowCount }
        }
        self.tiles = tiles
        self.tilesWide = max(wide, 1)
    }

    /// Ends after the sample under way, keeping the samples done (at least one).
    func stop() { isStopping = true }

    /// Estimated seconds left, from active-block-weighted throughput so far; nil until a sample is done.
    var secondsLeft: Double? {
        guard samplesDone > 0, weightedSamplesDone > 0 else { return nil }
        let remainingWork = activeBlockFraction * Double(max(targetSamples - samplesDone, 0))
        return renderingSeconds / weightedSamplesDone * remainingWork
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

    /// Renders until the target, full adaptive convergence, or a stop (then `accumulation` holds
    /// the finished pixels and `targetSamples` how many samples were reached). Before each job it
    /// waits while `shouldPause()` is true (the window is following the mouse). Throws
    /// `CancellationError` if the task is cancelled.
    func run(shouldPause: () -> Bool = { false }) async throws {
        guard let accumulation = renderer.makeAccumulationIfPossible(width: width, height: height) else {
            throw RenderError.tooBig
        }
        let usesBeam = renderer.canUseBeamPrepass(scene: scene, debugView: .shaded, width: width, height: height)
        // Compiled before the first job is encoded, off the main thread: a video whose later
        // frames switch on a function-constant option would otherwise freeze the window there.
        await renderer.ensurePipeline(for: scene.fractal, beam: usesBeam)
        try Task.checkCancellation()
        let beamDepth: MTLTexture? = usesBeam ? renderer.makeBeamDepth(width: width, height: height) : nil
        let useAdaptive = adaptiveSampling && targetSamples > Self.adaptiveMinSamples
        if useAdaptive {
            try await runAdaptive(accumulation: accumulation, beamDepth: beamDepth, shouldPause: shouldPause)
        } else {
            try await runUniform(accumulation: accumulation, beamDepth: beamDepth, shouldPause: shouldPause)
        }
    }

    private func runUniform(accumulation: MTLTexture, beamDepth: MTLTexture?,
                            shouldPause: () -> Bool) async throws {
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
            try await waitWhilePaused(shouldPause)
            if isStopping {
                targetSamples = max(1, (unit + tiles.count - 1) / tiles.count)
                if unit >= targetSamples * tiles.count { break }
            }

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

            try await runJob(commandBuffer)
            let done = unit / tiles.count
            weightedSamplesDone = Double(done)
            samplesDone = done
        }
        samplesDone = targetSamples
        weightedSamplesDone = Double(targetSamples)
        averageSamplesPerPixel = Double(targetSamples)
        presentSampleCount = targetSamples
        self.accumulation = accumulation
    }

    private func runAdaptive(accumulation: MTLTexture, beamDepth: MTLTexture?,
                             shouldPause: () -> Bool) async throws {
        guard let adaptive = renderer.makeAdaptiveTexturesIfPossible(width: width, height: height),
              let tileActiveBuffer = renderer.device.makeBuffer(
                length: (tiles.count + 1) * MemoryLayout<UInt32>.stride,
                options: .storageModeShared
              )
        else {
            throw RenderError.tooBig
        }
        let blockSize = Renderer.adaptiveBlockSize
        let totalBlocks = max(adaptive.blockCounts.width * adaptive.blockCounts.height, 1)
        let tileBlockCounts: [Int] = tiles.map { tile in
            let bx0 = tile.origin.x / blockSize
            let bx1 = (tile.origin.x + tile.size.width - 1) / blockSize
            let by0 = tile.origin.y / blockSize
            let by1 = (tile.origin.y + tile.size.height - 1) / blockSize
            return max((bx1 - bx0 + 1) * (by1 - by0 + 1), 1)
        }
        var tileActiveFractions = [Double](repeating: 1.0, count: tiles.count)
        var activeTiles = Array(0..<tiles.count)
        var activeBlocks = totalBlocks
        var totalBlockSamples = 0
        var encodedSetup = false
        var sample = 0
        var tileCursor = 0
        let exposureScale = Float(scene.post.exposureScale)

        while sample < targetSamples && !activeTiles.isEmpty {
            try Task.checkCancellation()
            if isStopping {
                // Finish the sample under way across active tiles, then normalize and save.
                targetSamples = max(1, sample + (tileCursor > 0 ? 1 : 0))
                if sample >= targetSamples { break }
            }
            try await waitWhilePaused(shouldPause)
            if isStopping {
                targetSamples = max(1, sample + (tileCursor > 0 ? 1 : 0))
                if sample >= targetSamples { break }
            }

            guard let commandBuffer = renderer.commandQueue.makeCommandBuffer() else {
                throw RenderError.gpuFailed("no command buffer")
            }
            if !encodedSetup {
                if let beamDepth {
                    renderer.encodeBeamPrepass(into: beamDepth, width: width, height: height,
                                               on: commandBuffer, scene: scene)
                }
                renderer.encodeClearAdaptiveBlocks(adaptive.blockCounts, on: commandBuffer)
                encodedSetup = true
            }

            var pixels = 0.0
            var evaluateAtSampleCount: Int?
            repeat {
                let tileIndex = activeTiles[tileCursor]
                let tile = tiles[tileIndex]
                renderer.encodeSample(into: accumulation, sampleIndex: sample, on: commandBuffer,
                                      scene: scene, debugView: .shaded, randomOffset: randomOffset,
                                      tile: tile, beamDepth: beamDepth,
                                      adaptiveVariance: adaptive.variance,
                                      adaptiveBlockCounts: adaptive.blockCounts)
                // Weight by this tile's own active-block share (not the global average) so a few
                // dense fractal tiles never pack excessive work into one GPU job when sky tiles drop.
                pixels += Double(tile.size.width * tile.size.height) * max(tileActiveFractions[tileIndex], 0.05)
                tileCursor += 1
                if tileCursor == activeTiles.count {
                    tileCursor = 0
                    totalBlockSamples += activeBlocks
                    weightedSamplesDone += activeBlockFraction
                    sample += 1
                    if !isStopping && sample < targetSamples
                        && sample >= Self.adaptiveMinSamples
                        && sample % Self.adaptiveCheckInterval == 0 {
                        evaluateAtSampleCount = sample
                        break
                    }
                    if isStopping { break }
                }
            } while sample < targetSamples && pixels < jobPixels

            if let checkCount = evaluateAtSampleCount {
                memset(tileActiveBuffer.contents(), 0, (tiles.count + 1) * MemoryLayout<UInt32>.stride)
                renderer.encodeEvaluateAdaptiveBlocks(
                    accumulation: accumulation,
                    variance: adaptive.variance,
                    blockCounts: adaptive.blockCounts,
                    tileActiveBuffer: tileActiveBuffer,
                    sampleCount: checkCount,
                    tileSide: tileSide,
                    tilesWide: tilesWide,
                    totalTiles: tiles.count,
                    exposureScale: exposureScale,
                    noiseThreshold: adaptiveNoiseThreshold,
                    on: commandBuffer
                )
            }

            try await runJob(commandBuffer)

            if evaluateAtSampleCount != nil {
                let counts = tileActiveBuffer.contents().bindMemory(to: UInt32.self, capacity: tiles.count + 1)
                for index in activeTiles {
                    tileActiveFractions[index] = min(Double(counts[index]) / Double(tileBlockCounts[index]), 1.0)
                }
                activeTiles = activeTiles.filter { counts[$0] > 0 }
                activeBlocks = Int(counts[tiles.count])
                activeBlockFraction = Double(activeBlocks) / Double(totalBlocks)
            }
            samplesDone = sample
        }

        try Task.checkCancellation()
        // Normalize every pixel by its block's actual sample count so Present.metal divides by 1.
        guard let normalizeBuffer = renderer.commandQueue.makeCommandBuffer() else {
            throw RenderError.gpuFailed("no command buffer")
        }
        renderer.encodeNormalizeAdaptiveAccumulation(accumulation, blockCounts: adaptive.blockCounts,
                                                     fallbackSamples: max(sample, 1), on: normalizeBuffer)
        let normStarted = Date()
        let normGPU = try await Self.commitAndWait(normalizeBuffer)
        try Task.checkCancellation()
        renderingSeconds += Date().timeIntervalSince(normStarted)
        gpuSeconds += normGPU / 1000

        samplesDone = targetSamples
        averageSamplesPerPixel = Double(totalBlockSamples) / Double(totalBlocks)
        presentSampleCount = 1
        self.accumulation = accumulation
    }

    /// Writes the finished render to `url` (after `run`).
    func save(as format: FinalRenderSettings.Format, to url: URL) async throws {
        guard let accumulation else { throw RenderError.notRendered }
        try await FinalImage.write(accumulation, samples: presentSampleCount, scene: scene, format: format,
                                   to: url, renderer: renderer)
    }

    /// The GPU half of `save` (after `run`): the finished picture for `format`, ready for
    /// `FinalImage.encode` on another thread (`presentedFrame(as:)` pairs the two); nil if the
    /// render never finished.
    func present(as format: FinalRenderSettings.Format) async throws -> [FinalImage.Picture]? {
        guard let accumulation else { return nil }
        return try await FinalImage.present(accumulation, samples: presentSampleCount, post: scene.post, format: format,
                                            renderer: renderer, focusRatio: Float(scene.lens.focus))
    }

    /// A finished picture off the GPU, with what writing it needs: a value another thread can
    /// write while the next frame renders, so the caller (a video, in `UI/`) handles no textures
    /// and no encoder.
    nonisolated struct PresentedFrame: Sendable {
        let pictures: [FinalImage.Picture]
        let scene: SceneModel
        let format: FinalRenderSettings.Format

        /// Reads back, compresses and writes (`FinalImage.encode`): slow, and off the main thread.
        func write(to url: URL) async throws {
            try await FinalImage.encode(pictures, scene: scene, format: format, to: url)
        }
    }

    /// `present(as:)` with the render's scene, ready to be written; nil if the render never
    /// finished.
    func presentedFrame(as format: FinalRenderSettings.Format) async throws -> PresentedFrame? {
        guard let pictures = try await present(as: format) else { return nil }
        return PresentedFrame(pictures: pictures, scene: scene, format: format)
    }

    /// Holds the render while `shouldPause` says so (the window is following the mouse). Stop
    /// ends the wait: the sample under way is finished even so, which is what Stop promises.
    private func waitWhilePaused(_ shouldPause: () -> Bool) async throws {
        while shouldPause(), !isStopping {
            isPaused = true
            try await Task.sleep(for: .milliseconds(50))  // throws if cancelled
        }
        isPaused = false
    }

    /// Runs one job on the GPU, adds its time to the totals and sizes the next job from it.
    private func runJob(_ commandBuffer: MTLCommandBuffer) async throws {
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
    }

    /// Commits and waits for the GPU without blocking the main thread; returns the job's GPU time.
    private static func commitAndWait(_ commandBuffer: MTLCommandBuffer) async throws -> Double {
        let (milliseconds, error) = await commandBuffer.commitAndWait()
        if let error { throw RenderError.gpuFailed(error) }
        return milliseconds
    }
}
