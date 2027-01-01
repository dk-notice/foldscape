import Metal
import os
import QuartzCore

/// Owns every Metal object and turns snapshots of the model into images, one sample at a time.
/// Each `encodeSample` adds one sample per pixel to an accumulation image (a running sum
/// in 32-bit float); `encodePresent` turns that sum into the picture. It doesn't know where
/// the picture goes: `ViewportRenderer` aims it at the window each frame, and
/// `renderOffscreen` at a texture in memory (the reference-image tests), and `FinalRender`
/// draws a large image tile by tile.
final class Renderer {
    let device: MTLDevice
    private let library: MTLLibrary
    let commandQueue: MTLCommandQueue
    /// Disk-backed `MTLBinaryArchive` cache (nil in tests unless an isolated folder is passed).
    private let pipelineCache: PipelineCache?
    /// Where this renderer's background compiles wait their turn: the one queue every renderer
    /// shares, unless a test gave it one of its own to hold.
    private let backgroundCompiles: OperationQueue
    /// The present pass has no function constants, so one pipeline serves every scene.
    private let presentPipeline: MTLComputePipelineState
    /// Optical bloom pyramid pipelines (no function constants; run only when `post.bloom > 0`).
    private let bloomPrefilterPipeline: MTLComputePipelineState
    private let bloomDownsamplePipeline: MTLComputePipelineState
    private let bloomUpsamplePipeline: MTLComputePipelineState
    /// Cached 5-level `rgba16Float` bloom mip chain keyed to the output resolution.
    private var bloomMips: [MTLTexture] = []
    private var bloomOutputSize = SIMD2<Int>(0, 0)
    private static let bloomMipLevels = 5
    /// Adaptive export sampling helper kernels (no function constants).
    private let clearAdaptiveBlocksPipeline: MTLComputePipelineState
    private let evaluateAdaptiveBlocksPipeline: MTLComputePipelineState
    private let normalizeAdaptivePipeline: MTLComputePipelineState
    /// Pixel block size of adaptive export convergence checks (8×8 full-res pixels per block).
    static let adaptiveBlockSize = 8
    /// One compiled kernel per (plane count, option flags) combination: 6 plain plane-count
    /// kernels plus the launch scene's key are warmed in the background at launch; any other
    /// option combination builds on first use (and reloads from the on-disk binary archive).
    private var pipelines: [PipelineKey: MTLComputePipelineState] = [:]
    /// Coarse beam-prepass pipelines compiled lazily on demand (small kernel, no path tracer).
    private var beamPipelines: [PipelineKey: MTLComputePipelineState] = [:]
    /// Pixel block size of the conservative coarse beam prepass (8×8 full-res pixels per beam).
    static let beamBlockSize = 8

    /// Offscreen pictures (tests, 8-bit PNGs): 8-bit sRGB. The shader writes linear light and
    /// the GPU encodes it.
    static let pixelFormat = MTLPixelFormat.bgra8Unorm_srgb
    /// The window: 16-bit float, linear light, tagged extended linear sRGB (`ViewportRenderer`),
    /// so values above 1 reach an HDR screen as light brighter than white. macOS converts to
    /// the screen's own colours, so the picture also matches the saved images.
    static let windowPixelFormat = MTLPixelFormat.rgba16Float
    /// 32-bit float per channel: a sum of thousands of samples keeps full precision.
    static let accumulationPixelFormat = MTLPixelFormat.rgba32Float

    /// `compileQueue`: for a test that holds queued compiles to look at them; holding the shared
    /// queue would hold every other test's compiles too.
    init(cacheDirectory: URL? = PipelineCache.defaultDirectory, cacheKey: String? = nil,
         compileQueue: OperationQueue? = nil) {
        // No Metal means no app, so failing loudly beats limping on with a blank window.
        guard let device = MTLCreateSystemDefaultDevice() else { fatalError("Metal is not available") }
        guard let queue = device.makeCommandQueue() else { fatalError("Could not create a command queue") }
        // The default library holds every .metal file compiled into the app.
        guard let library = device.makeDefaultLibrary() else { fatalError("No shader library in the app") }
        self.device = device
        self.library = library
        backgroundCompiles = compileQueue ?? Self.compileQueue
        commandQueue = queue
        if let cacheDirectory, let key = cacheKey ?? PipelineCache.defaultCacheKey(device: device) {
            pipelineCache = PipelineCache(device: device, directory: cacheDirectory, cacheKey: key)
        } else {
            pipelineCache = nil
        }
        do {
            guard let present = library.makeFunction(name: "presentImage"),
                  let bloomPrefilter = library.makeFunction(name: "bloomPrefilter"),
                  let bloomDownsample = library.makeFunction(name: "bloomDownsample"),
                  let bloomUpsample = library.makeFunction(name: "bloomUpsample"),
                  let clearAdaptive = library.makeFunction(name: "clearAdaptiveBlocks"),
                  let evalAdaptive = library.makeFunction(name: "evaluateAdaptiveBlocks"),
                  let normAdaptive = library.makeFunction(name: "normalizeAdaptiveAccumulation")
            else { throw RendererError.missingFunction }
            presentPipeline = try Self.compileComputePipeline(function: present, device: device, cache: pipelineCache)
            bloomPrefilterPipeline = try Self.compileComputePipeline(function: bloomPrefilter, device: device, cache: pipelineCache)
            bloomDownsamplePipeline = try Self.compileComputePipeline(function: bloomDownsample, device: device, cache: pipelineCache)
            bloomUpsamplePipeline = try Self.compileComputePipeline(function: bloomUpsample, device: device, cache: pipelineCache)
            clearAdaptiveBlocksPipeline = try Self.compileComputePipeline(function: clearAdaptive, device: device, cache: pipelineCache)
            evaluateAdaptiveBlocksPipeline = try Self.compileComputePipeline(function: evalAdaptive, device: device, cache: pipelineCache)
            normalizeAdaptivePipeline = try Self.compileComputePipeline(function: normAdaptive, device: device, cache: pipelineCache)
        } catch {
            fatalError("Could not build the fixed render pipelines: \(error)")
        }
        Self.warmListedKernelsOnce(library: library, device: device)
    }

    var pipelineCacheHits: Int { pipelineCache?.hits ?? 0 }
    var pipelineCacheMisses: Int { pipelineCache?.misses ?? 0 }
    var pipelineCacheLoadedFromDisk: Bool { pipelineCache?.loadedFromDisk ?? false }
    var pipelineCacheArchiveURL: URL? { pipelineCache?.archiveURL }

    func flushPipelineCache() { pipelineCache?.flushNow() }

    private enum RendererError: Error { case missingFunction }

    /// A fresh accumulation image. Its contents don't matter: the first sample overwrites them.
    /// `.private` (GPU only) for the window; `.shared` when the CPU reads it back (tests).
    func makeAccumulation(width: Int, height: Int, storageMode: MTLStorageMode = .private) -> MTLTexture {
        guard let texture = makeAccumulationIfPossible(width: width, height: height, storageMode: storageMode) else {
            fatalError("Could not create the accumulation image")
        }
        return texture
    }

    /// The same, or nil if Metal can't make one this big (a huge final render).
    func makeAccumulationIfPossible(width: Int, height: Int, storageMode: MTLStorageMode = .private) -> MTLTexture? {
        device.makeTexture2D(Self.accumulationPixelFormat, width: max(width, 1), height: max(height, 1),
                             usage: [.shaderRead, .shaderWrite], storageMode: storageMode)
    }

    /// How many shape kernels were compiled while encoding, holding up the main thread. Background
    /// work (final renders, probes, thumbnails) and the window's frames must never add to it: they
    /// await `ensurePipeline` first (for tests).
    private(set) var compilesWhileEncoding = 0

    /// The kernel compiled for these constants, from the cache or built now.
    private func pipeline(_ key: PipelineKey) -> MTLComputePipelineState {
        if let cached = pipelines[key] { return cached }
        compilesWhileEncoding += 1
        let built = Self.makePipeline(key, kernel: Self.sampleKernel, library: library, device: device, cache: pipelineCache)
        pipelines[key] = built
        return built
    }

    /// Ensures the pipeline for `fractal` is compiled off the main thread before encoding,
    /// so background jobs (thumbnails, final renders, probes) never stall the window with a
    /// synchronous compile. `beam`: the coarse beam prepass's kernel too, for a job that runs it.
    /// `urgent`: the window is waiting for it, so it takes the next free lane ahead of thumbnails'
    /// compiles still queued.
    func ensurePipeline(for fractal: Fractal, beam: Bool = false, urgent: Bool = false) async {
        await buildMissing(PipelineKey(for: fractal), beam: beam, urgent: urgent)
    }

    /// Compiles whichever of `key`'s kernels aren't there yet, off the main thread. Callers that
    /// want the same kernel at the same time share one compile (several presets share a kernel, and
    /// a probe or final render can want the one a thumbnail is compiling).
    private func buildMissing(_ key: PipelineKey, beam: Bool, urgent: Bool = false) async {
        if pipelines[key] == nil {
            let built = await sharedBuild(key, kernel: Self.sampleKernel, urgent: urgent, building: \.buildingPipelines)
            if pipelines[key] == nil { pipelines[key] = built }
        }
        if beam, beamPipelines[key] == nil {
            let built = await sharedBuild(key, kernel: Self.beamKernel, urgent: urgent, building: \.buildingBeamPipelines)
            if beamPipelines[key] == nil { beamPipelines[key] = built }
        }
    }

    /// One background compile, queued or running: its result, and the queue entry, kept so a
    /// later caller can move it ahead.
    private struct Build {
        let task: Task<MTLComputePipelineState, Never>
        let operation: BlockOperation
    }

    /// Background compiles under way, by key, so a second caller waits for the first's result.
    private var buildingPipelines: [PipelineKey: Build] = [:]
    private var buildingBeamPipelines: [PipelineKey: Build] = [:]

    private func sharedBuild(
        _ key: PipelineKey, kernel: String, urgent: Bool,
        building: ReferenceWritableKeyPath<Renderer, [PipelineKey: Build]>
    ) async -> MTLComputePipelineState {
        if let underWay = self[keyPath: building][key] {
            // The window wants a kernel a thumbnail asked for first: move that compile ahead of
            // the others still queued, as if the window had asked first. (Until 2026-12-24 the
            // window's urgency was lost here.) No effect once the compile is running.
            if urgent { underWay.operation.queuePriority = .veryHigh }
            return await underWay.task.value
        }
        let operation = BlockOperation()
        if urgent { operation.queuePriority = .veryHigh }
        let task = Task { [library, device, pipelineCache, backgroundCompiles] in
            await withCheckedContinuation { continuation in
                operation.addExecutionBlock {
                    continuation.resume(returning: Self.makePipeline(key, kernel: kernel, library: library,
                                                                     device: device, cache: pipelineCache))
                }
                backgroundCompiles.addOperation(operation)
            }
        }
        self[keyPath: building][key] = Build(task: task, operation: operation)
        let built = await task.value
        self[keyPath: building][key] = nil
        return built
    }

    /// The queue priority of `fractal`'s path-tracer compile while it is queued or running; nil
    /// when none is under way (for tests).
    func compilePriority(for fractal: Fractal) -> Operation.QueuePriority? {
        buildingPipelines[PipelineKey(for: fractal)]?.operation.queuePriority
    }

    /// Runs `work` on the compile queue, in its turn (for the tests' own kernels, so they and the
    /// renderer's together never compile more at once than the queue's lanes).
    nonisolated static func onCompileQueue(_ work: @escaping @Sendable () -> Void) {
        compileQueue.addOperation(work)
    }

    /// True when the exact compiled kernel for `fractal` is already in cache: the window asks
    /// before each frame, and compiles in the background when it isn't.
    func hasCachedPipeline(for fractal: Fractal) -> Bool {
        pipelines[PipelineKey(for: fractal)] != nil
    }

    /// The same for the coarse beam prepass's kernel.
    func hasCachedBeamPipeline(for fractal: Fractal) -> Bool {
        beamPipelines[PipelineKey(for: fractal)] != nil
    }

    /// Whether the window can draw `fractal` now: its kernel, and in the Shaded view the beam
    /// prepass's too (`canUseBeamPrepass`), compiled one after the other. One answer for the
    /// window's frame and for the pointer (`ViewportView.kernelIsReady`), so a double-click is
    /// never taken for a shape the window isn't showing yet.
    func hasWindowKernels(for fractal: Fractal, shaded: Bool) -> Bool {
        hasCachedPipeline(for: fractal) && (!shaded || hasCachedBeamPipeline(for: fractal))
    }

    /// Builds the launch scene's key (if it has options) and the 6 plain plane-count kernels off
    /// the main thread, ordered nearest to `current.planeCount`. Already-compiled keys are skipped.
    func warmPipelinesInBackground(startingWith current: PipelineKey) {
        var keys: [PipelineKey] = []
        if current.hasOptions { keys.append(current) }
        let planeCounts = Fractal.planeCountRange.sorted { abs($0 - current.planeCount) < abs($1 - current.planeCount) }
        keys.append(contentsOf: planeCounts.map { PipelineKey(planeCount: $0) })
        buildInBackground(keys)
    }

    /// Builds `keys` in order, each off the main thread; warms both `renderSample` and `beamPrepass`
    /// so the first shaded frame never stalls `@MainActor` compiling the beam prepass.
    private func buildInBackground(_ keys: [PipelineKey]) {
        Task(priority: .utility) { [weak self] in
            for key in keys {
                guard let self else { return }
                await buildMissing(key, beam: true)
            }
        }
    }

    /// The two kernels compiled per `PipelineKey`: the path tracer and the coarse beam prepass.
    nonisolated private static let sampleKernel = "renderSample"
    nonisolated private static let beamKernel = "beamPrepass"

    /// Where background compiles run. A compile blocks its thread for seconds (13 s measured for
    /// the largest of the built-in presets' kernels, step 66b), so they get threads of their own instead of Swift's shared
    /// pool, and run at user-initiated priority: the Studio Drawer's thumbnails wait on them, and
    /// macOS keeps lower-priority work mostly on the efficiency cores. One lane per core: Metal's
    /// compiler speeds up far less than the lane count, but more lanes still measured faster
    /// (`docs/features/rendering.md`, "Compiling kernels in parallel").
    nonisolated private static let compileQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "io.github.dk-notice.Foldscape.compile"
        // Under shader validation one lane, so the queue's own order (the window's compile first)
        // still decides which compile is next; `CompileLimit` then holds the other paths back too.
        queue.maxConcurrentOperationCount = CompileLimit.shared.oneAtATime
            ? 1 : max(2, ProcessInfo.processInfo.activeProcessorCount)
        queue.qualityOfService = .userInitiated
        return queue
    }()

    nonisolated private static func makePipeline(_ key: PipelineKey, kernel: String, library: MTLLibrary,
                                                 device: MTLDevice,
                                                 cache: PipelineCache?) -> MTLComputePipelineState {
        do {
            return try tryingTwice {
                try compile(key, kernel: kernel, library: library, device: device, cache: cache)
            }
        } catch {
            fatalError("Could not build the \(kernel) pipeline for \(key), tried twice: \(error)")
        }
    }

    /// `attempt`'s result, from a second try when the first throws. For a kernel's compile:
    /// Apple's compiler runs in a process of its own (`MTLCompilerService`), which can die
    /// mid-compile (seen under Metal shader validation, where it ran out of memory 15 times in
    /// one run, 2026-12-24) and is started afresh for the next compile, so one more try is
    /// likely to work where stopping the app would lose up to 15 s of edits. A kernel that
    /// can't compile at all throws again, and the app still stops: every caller needs a
    /// kernel, and none has a picture to show without one.
    nonisolated static func tryingTwice<Value>(_ attempt: () throws -> Value) throws -> Value {
        do {
            return try attempt()
        } catch {
            FileHandle.standardError.write(Data("Foldscape: a kernel compile failed, trying once more: \(error)\n".utf8))
            return try attempt()
        }
    }

    /// Kernels being compiled right now, on any thread and for any renderer.
    nonisolated private static let compilesUnderWay = CompilesUnderWay()

    /// Compiles one kernel, on the calling thread. A caller that wants a kernel another thread is
    /// compiling waits for that compile and then gets it from macOS's shader cache at once,
    /// instead of compiling it a second time beside the first. `forWarmUp`: the test runs'
    /// warm-up is compiling it ahead of need, not a caller that needs it now.
    nonisolated private static func compile(_ key: PipelineKey, kernel: String, library: MTLLibrary,
                                            device: MTLDevice, cache: PipelineCache?,
                                            forWarmUp: Bool = false) throws -> MTLComputePipelineState {
        let listed = KernelList.Kernel(name: kernel, key: key)
        compilesUnderWay.begin(listed)
        defer { compilesUnderWay.end(listed) }
        // The test run's warm-up has compiled it: take that one. Not for a renderer with a
        // binary archive, whose compiles must go through the archive, nor for another GPU.
        if cache == nil, !forWarmUp,
           let warmed = warmedKernels.withLock({ $0[listed] }), warmed.device.registryID == device.registryID {
            KernelList.forTestRun?.noteCompile(of: listed, seconds: 0, askedFor: true)
            return warmed
        }
        // Inside the limit from here, after the wait for another thread's compile of this same
        // kernel: a waiter must not hold the one place while the compile it waits for needs it.
        // The time noted is then the compile's own, not the wait for its turn.
        let (built, start) = try CompileLimit.shared.run {
            let start = CACurrentMediaTime()
            let function = try library.makeFunction(name: kernel, constantValues: key.constantValues)
            return (try compileComputePipeline(function: function, device: device, cache: cache), start)
        }
        KernelList.forTestRun?.noteCompile(of: listed, seconds: CACurrentMediaTime() - start,
                                           askedFor: !forWarmUp)
        if forWarmUp { warmedKernels.withLock { $0[listed] = built } }
        return built
    }

    private static var listedKernelsWarmed = false

    /// Starts the test run's warm-up without a renderer: the test host calls it at launch, so
    /// the compiles are under way before the first test asks for a kernel.
    static func warmListedKernels() {
        guard KernelList.forTestRun != nil, let device = MTLCreateSystemDefaultDevice(),
              let library = device.makeDefaultLibrary() else { return }
        warmListedKernelsOnce(library: library, device: device)
    }

    /// In a full test run only (`KernelList.forTestRun`): compiles the kernels the last full runs
    /// asked for on the compile queue, started by the test host at launch (`warmListedKernels`),
    /// or else by the first renderer made. Without it a test run after a shader edit compiles
    /// them one at a time on the main thread, where every other test waits
    /// (`docs/features/rendering.md`, "Warming the tests' kernels"). Low priority within the
    /// queue, so a test awaiting `ensurePipeline` gets the next free lane. Each compiled kernel
    /// is kept (`warmedKernels`) and handed to the renderer that asks for it. A kernel that no
    /// longer compiles is skipped.
    private static func warmListedKernelsOnce(library: MTLLibrary, device: MTLDevice) {
        guard !listedKernelsWarmed, let list = KernelList.forTestRun else { return }
        listedKernelsWarmed = true
        for kernel in list.slowestFirst where kernel.name == sampleKernel || kernel.name == beamKernel {
            let warm = BlockOperation {
                _ = try? compile(kernel.key, kernel: kernel.name, library: library, device: device,
                                 cache: nil, forWarmUp: true)
            }
            warm.queuePriority = .low
            compileQueue.addOperation(warm)
        }
    }

    /// The kernels the test run's warm-up compiled, kept for the run and handed to the renderer
    /// that asks (`compile`). Until 2027-01-01 they were dropped, and each renderer compiled its
    /// own again, counting on macOS's shader cache to answer at once.
    nonisolated private static let warmedKernels =
        OSAllocatedUnfairLock<[KernelList.Kernel: MTLComputePipelineState]>(initialState: [:])

    /// The coarse beam-prepass kernel for these constants, compiled lazily on first use.
    private func beamPipeline(_ key: PipelineKey) -> MTLComputePipelineState {
        if let cached = beamPipelines[key] { return cached }
        compilesWhileEncoding += 1
        let built = Self.makePipeline(key, kernel: Self.beamKernel, library: library, device: device, cache: pipelineCache)
        beamPipelines[key] = built
        return built
    }

    nonisolated private static func compileComputePipeline(function: MTLFunction, device: MTLDevice,
                                                           cache: PipelineCache?) throws -> MTLComputePipelineState {
        try CompileLimit.shared.run {
            if let cache {
                return try cache.makeComputePipelineState(function: function)
            }
            return try device.makeComputePipelineState(function: function)
        }
    }

    /// True when the conservative coarse beam prepass is safe and worthwhile for this render:
    /// shaded pinhole views large enough to amortize the pass, with no sphere fold (whose running
    /// derivative is approximate).
    func canUseBeamPrepass(scene: SceneModel, debugView: DebugView, width: Int, height: Int) -> Bool {
        guard debugView == .shaded, width >= 64, height >= 64 else { return false }
        guard scene.lens.aperture <= 0 else { return false }
        let hasSphereFold = scene.fractal.sphereFold
            || (scene.fractal.schedule.isEnabled && scene.fractal.schedule.sphereFold)
        return !hasSphereFold
    }

    /// Allocates a coarse beam-depth texture sized for a `width × height` render.
    func makeBeamDepth(width: Int, height: Int) -> MTLTexture? {
        let bw = Self.blockCount(width, blockSize: Self.beamBlockSize)
        let bh = Self.blockCount(height, blockSize: Self.beamBlockSize)
        return device.makeTexture2D(.r32Float, width: bw, height: bh,
                                    usage: [.shaderRead, .shaderWrite], storageMode: .private)
    }

    /// Encodes the conservative coarse beam prepass into `beamDepth` for a `width × height` render.
    func encodeBeamPrepass(into beamDepth: MTLTexture, width: Int, height: Int,
                           on commandBuffer: MTLCommandBuffer, scene: SceneModel) {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        var frame = FrameUniforms(
            resolution: simd_uint2(UInt32(width), UInt32(height)),
            sampleIndex: 0,
            randomOffset: 0,
            jitter: SIMD2(-1, -1),
            debugView: .shaded,
            writesGuides: 0,
            tileOrigin: simd_uint2(0, 0),
            detailHeight: 0,
            beamBlockSize: UInt32(Self.beamBlockSize),
            adaptiveBlockSize: 0,
            writesDriver: 0
        )
        let aspect = Double(width) / Double(height)
        var cameraUniforms = CameraUniforms(scene.camera, lens: scene.lens, aspect: aspect)
        var fractalUniforms = FractalUniforms(scene.fractal, placement: scene.placement)
        let pipeline = beamPipeline(PipelineKey(for: scene.fractal))
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(beamDepth, index: 0)
        encoder.setBytes(&frame, length: MemoryLayout<FrameUniforms>.stride, index: 0)
        encoder.setBytes(&cameraUniforms, length: MemoryLayout<CameraUniforms>.stride, index: 1)
        encoder.setBytes(&fractalUniforms, length: MemoryLayout<FractalUniforms>.stride, index: 2)
        Self.dispatch(encoder, pipeline, width: beamDepth.width, height: beamDepth.height,
                      groupWidth: Self.sampleGroupWidth)
        encoder.endEncoding()
    }

    /// Bound in place of the guide images when there are none (the kernel doesn't write them),
    /// of the denoised image when there's none (the present pass doesn't read it), and of the
    /// beam-depth texture when the beam prepass is not active.
    private lazy var placeholderGuide = makePlaceholder(usage: .shaderWrite)
    private lazy var placeholderDenoised = makePlaceholder(usage: .shaderRead)
    private lazy var placeholderBloom = makePlaceholder(usage: .shaderRead)
    private lazy var placeholderBeamDepth = makePlaceholder(.r32Float, usage: .shaderRead)
    private lazy var placeholderAdaptiveVariance = makePlaceholder(.r32Float, usage: [.shaderRead, .shaderWrite])
    private lazy var placeholderAdaptiveBlockCounts = makePlaceholder(.r16Uint, usage: .shaderRead)
    private lazy var placeholderBandWeights = makePlaceholder(.r8Unorm, usage: .shaderRead)
    private var bandWeights: (weights: [UInt8], texture: MTLTexture)?
    private lazy var placeholderDriver = makePlaceholder(DriverImage.pixelFormat, usage: [.shaderRead, .shaderWrite])

    /// Allocates the per-pixel Welford M2 texture (`r32Float`, 4 bytes/pixel) and per-8×8-block
    /// converged-sample texture (`r16Uint`) for an adaptive `FinalRender`.
    func makeAdaptiveTexturesIfPossible(width: Int, height: Int) -> (variance: MTLTexture, blockCounts: MTLTexture)? {
        let w = max(width, 1), h = max(height, 1)
        let bw = Self.blockCount(w, blockSize: Self.adaptiveBlockSize)
        let bh = Self.blockCount(h, blockSize: Self.adaptiveBlockSize)
        guard let variance = device.makeTexture2D(.r32Float, width: w, height: h,
                                                  usage: [.shaderRead, .shaderWrite], storageMode: .private),
              let blockCounts = device.makeTexture2D(.r16Uint, width: bw, height: bh,
                                                     usage: [.shaderRead, .shaderWrite], storageMode: .private)
        else { return nil }
        return (variance, blockCounts)
    }

    func encodeClearAdaptiveBlocks(_ blockCounts: MTLTexture, on commandBuffer: MTLCommandBuffer) {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        encoder.setComputePipelineState(clearAdaptiveBlocksPipeline)
        encoder.setTexture(blockCounts, index: 0)
        Self.dispatch(encoder, clearAdaptiveBlocksPipeline, width: blockCounts.width, height: blockCounts.height)
        encoder.endEncoding()
    }

    func encodeEvaluateAdaptiveBlocks(accumulation: MTLTexture, variance: MTLTexture, blockCounts: MTLTexture,
                                      tileActiveBuffer: MTLBuffer, sampleCount: Int, tileSide: Int,
                                      tilesWide: Int, totalTiles: Int, exposureScale: Float, noiseThreshold: Float,
                                      on commandBuffer: MTLCommandBuffer) {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        var params = AdaptiveEvaluateUniforms(
            resolution: simd_uint2(UInt32(accumulation.width), UInt32(accumulation.height)),
            sampleCount: UInt32(clamping: sampleCount),
            blockSize: UInt32(Self.adaptiveBlockSize),
            tileSide: UInt32(max(tileSide, 1)),
            tilesWide: UInt32(max(tilesWide, 1)),
            totalTiles: UInt32(max(totalTiles, 1)),
            exposureScale: exposureScale,
            noiseThreshold: noiseThreshold
        )
        encoder.setComputePipelineState(evaluateAdaptiveBlocksPipeline)
        encoder.setTexture(accumulation, index: 0)
        encoder.setTexture(variance, index: 1)
        encoder.setTexture(blockCounts, index: 2)
        encoder.setBuffer(tileActiveBuffer, offset: 0, index: 0)
        encoder.setBytes(&params, length: MemoryLayout<AdaptiveEvaluateUniforms>.stride, index: 1)
        Self.dispatch(encoder, evaluateAdaptiveBlocksPipeline, width: blockCounts.width, height: blockCounts.height)
        encoder.endEncoding()
    }

    func encodeNormalizeAdaptiveAccumulation(_ accumulation: MTLTexture, blockCounts: MTLTexture,
                                             fallbackSamples: Int, on commandBuffer: MTLCommandBuffer) {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        var params = AdaptiveNormalizeUniforms(
            blockSize: UInt32(Self.adaptiveBlockSize),
            fallbackSamples: UInt32(clamping: max(fallbackSamples, 1))
        )
        encoder.setComputePipelineState(normalizeAdaptivePipeline)
        encoder.setTexture(accumulation, index: 0)
        encoder.setTexture(blockCounts, index: 1)
        encoder.setBytes(&params, length: MemoryLayout<AdaptiveNormalizeUniforms>.stride, index: 0)
        Self.dispatch(encoder, normalizeAdaptivePipeline, width: accumulation.width, height: accumulation.height)
        encoder.endEncoding()
    }

    /// How many blocks of `blockSize` pixels cover `pixels`, rounding up; at least one.
    nonisolated static func blockCount(_ pixels: Int, blockSize: Int) -> Int {
        max((pixels + blockSize - 1) / blockSize, 1)
    }

    private func makePlaceholder(_ format: MTLPixelFormat = .rgba16Float, usage: MTLTextureUsage) -> MTLTexture {
        guard let texture = device.makeTexture2D(format, width: 1, height: 1, usage: usage) else {
            fatalError("Could not create a \(format) placeholder texture")
        }
        return texture
    }

    /// Encodes the main kernel: one GPU thread per pixel of `accumulation`, adding one sample
    /// to each. `sampleIndex` 0 starts a new sum, overwriting the old one. The rest is optional
    /// (the denoiser's parts are left out by offscreen renders: tests, `FinalRender`):
    /// - `randomOffset`: added to the sample index for the random numbers, so successive
    ///   one-sample frames get fresh noise.
    /// - `jitter`: one sub-pixel shift for the whole frame, 0…1 (`Denoiser.jitter`); nil for
    ///   the centre on sample 0 and a random point per pixel after.
    /// - `guides`: written by this sample if given, at the accumulation's size.
    /// - `previousCamera`: where the camera was last frame, for the motion guide and debug view
    ///   (nil: no motion).
    /// - `camera`: rays from these uniforms instead of the scene's camera (the surface probe).
    /// - `tile`: only this part of the image (inside it), for `FinalRender`; nil for all of it.
    ///   Each pixel gets the same sample whichever way the image is split.
    /// - `detailHeight`: reference vertical pixel count for `pixelAngle` (0: use `accumulation.height`
    ///   untouched; >0: march/normal/bounce detail as if rendered at `max(height, detailHeight)`).
    func encodeSample(into accumulation: MTLTexture, sampleIndex: Int, on commandBuffer: MTLCommandBuffer,
                      scene: SceneModel, debugView: DebugView, randomOffset: Int = 0,
                      jitter: SIMD2<Float>? = nil, guides: GuideImages? = nil, previousCamera: OrbitCamera? = nil,
                      camera: CameraUniforms? = nil, tile: MTLRegion? = nil, detailHeight: Float = 0,
                      beamDepth: MTLTexture? = nil, adaptiveVariance: MTLTexture? = nil,
                      adaptiveBlockCounts: MTLTexture? = nil, driver: MTLTexture? = nil) {
        let tile = tile ?? MTLRegionMake2D(0, 0, accumulation.width, accumulation.height)
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        let useAdaptive = adaptiveVariance != nil && adaptiveBlockCounts != nil
        var frame = FrameUniforms(
            resolution: simd_uint2(UInt32(accumulation.width), UInt32(accumulation.height)),
            sampleIndex: UInt32(clamping: sampleIndex),
            randomOffset: UInt32(truncatingIfNeeded: randomOffset),
            jitter: jitter ?? SIMD2(-1, -1),  // below 0: the per-pixel random spread
            debugView: debugView,
            writesGuides: guides == nil ? 0 : 1,
            tileOrigin: simd_uint2(UInt32(tile.origin.x), UInt32(tile.origin.y)),
            detailHeight: detailHeight.isFinite && detailHeight > 0 ? detailHeight : 0,
            beamBlockSize: beamDepth == nil ? 0 : UInt32(Self.beamBlockSize),
            adaptiveBlockSize: useAdaptive ? UInt32(Self.adaptiveBlockSize) : 0,
            writesDriver: driver == nil ? 0 : 1
        )
        // `SettingReachesGPUTests.sent` builds these uniforms the same way: a new one goes there too.
        let aspect = Double(accumulation.width) / Double(accumulation.height)
        var cameraUniforms = camera ?? CameraUniforms(scene.camera, lens: scene.lens, aspect: aspect)
        // The motion guide uses only the previous camera's pinhole projection; the lens is irrelevant there.
        var previousCameraUniforms = CameraUniforms(previousCamera ?? scene.camera, lens: scene.lens, aspect: aspect)
        var fractalUniforms = FractalUniforms(scene.fractal, placement: scene.placement)
        var lightingUniforms = LightingUniforms(scene)
        var materialUniforms = MaterialUniforms(scene)

        let renderPipeline = pipeline(PipelineKey(for: scene.fractal))
        encoder.setComputePipelineState(renderPipeline)
        encoder.setTexture(accumulation, index: 0)
        encoder.setTexture(guides?.depth ?? placeholderGuide, index: 1)
        encoder.setTexture(guides?.motion ?? placeholderGuide, index: 2)
        encoder.setTexture(guides?.normal ?? placeholderGuide, index: 3)
        encoder.setTexture(guides?.albedo ?? placeholderGuide, index: 4)
        encoder.setTexture(guides?.specularAlbedo ?? placeholderGuide, index: 5)
        encoder.setTexture(guides?.roughness ?? placeholderGuide, index: 6)
        encoder.setTexture(beamDepth ?? placeholderBeamDepth, index: 7)
        encoder.setTexture(adaptiveVariance ?? placeholderAdaptiveVariance, index: 8)
        encoder.setTexture(adaptiveBlockCounts ?? placeholderAdaptiveBlockCounts, index: 9)
        encoder.setTexture(driver ?? placeholderDriver, index: 10)
        encoder.setBytes(&frame, length: MemoryLayout<FrameUniforms>.stride, index: 0)
        encoder.setBytes(&cameraUniforms, length: MemoryLayout<CameraUniforms>.stride, index: 1)
        encoder.setBytes(&fractalUniforms, length: MemoryLayout<FractalUniforms>.stride, index: 2)
        encoder.setBytes(&lightingUniforms, length: MemoryLayout<LightingUniforms>.stride, index: 3)
        encoder.setBytes(&materialUniforms, length: MemoryLayout<MaterialUniforms>.stride, index: 4)
        encoder.setBytes(&previousCameraUniforms, length: MemoryLayout<CameraUniforms>.stride, index: 5)
        Self.dispatch(encoder, renderPipeline, width: tile.size.width, height: tile.size.height,
                      groupWidth: Self.sampleGroupWidth)
        encoder.endEncoding()
    }

    /// Encodes the present pass: the average of the `sampleCount` samples in `accumulation`,
    /// through the post stack (`post`) for the shaded view, written into `output` (a writable
    /// texture, the same size or larger: a smaller accumulation is stretched).
    /// With `denoised` (the denoiser's output, at the output's size, scaled like a sum of
    /// `denoisedSampleCount` samples), the picture is `denoisedWeight` of it and the rest the
    /// raw average. Nothing here changes the samples, so it can run again on the same
    /// accumulation with different post settings. `headroom` above 1 stretches the highlights
    /// for an HDR screen (only useful into a float texture). `mode`: what to write (`PresentOutput`).
    func encodePresent(from accumulation: MTLTexture, sampleCount: Int, into output: MTLTexture,
                       on commandBuffer: MTLCommandBuffer, debugView: DebugView, post: Post, headroom: Float = 1,
                       denoised: MTLTexture? = nil, denoisedSampleCount: Int = 1, denoisedWeight: Float = 1,
                       mode: PresentOutput = .picture, focusRatio: Float = 1,
                       driver: MTLTexture? = nil, highlight: BandHighlight? = nil) {
        // The band highlight needs the driver image of this very picture; without one, none.
        let highlight = driver == nil || debugView != .shaded || mode != .picture ? nil : highlight
        let effectiveDenoisedWeight: Float = denoised == nil ? 0 : denoisedWeight
        var bloomTexture: MTLTexture = placeholderBloom
        var post = post
        if debugView == .shaded && post.bloom > 0 {
            if let mips = bloomPyramid(forWidth: output.width, height: output.height) {
                encodeBloom(from: accumulation, sampleCount: sampleCount, denoised: denoised,
                            denoisedSampleCount: denoisedSampleCount, denoisedWeight: effectiveDenoisedWeight,
                            post: post, into: mips, on: commandBuffer)
                bloomTexture = mips[0]
            } else {
                // The GPU couldn't give the bloom its textures (out of memory): this picture goes
                // without. The present pass would otherwise add the placeholder, which nothing
                // has written, at the Bloom setting's strength. Not reached by a test: no test
                // can make the allocation fail.
                post.bloom = 0
            }
        }
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        // `SettingReachesGPUTests.sent` builds these uniforms the same way: a new one goes there too.
        var present = PresentUniforms(sampleCount: sampleCount, debugView: debugView,
                                      denoisedWeight: effectiveDenoisedWeight,
                                      denoisedSampleCount: denoisedSampleCount, post: post, headroom: headroom,
                                      output: mode, height: output.height, focusRatio: focusRatio,
                                      highlight: highlight)
        encoder.setComputePipelineState(presentPipeline)
        encoder.setTexture(accumulation, index: 0)
        encoder.setTexture(output, index: 1)
        encoder.setTexture(denoised ?? placeholderDenoised, index: 2)
        encoder.setTexture(bloomTexture, index: 3)
        encoder.setTexture(highlight == nil ? placeholderDriver : driver, index: 4)
        encoder.setTexture(highlight.flatMap(bandWeightsTexture) ?? placeholderBandWeights, index: 5)
        encoder.setBytes(&present, length: MemoryLayout<PresentUniforms>.stride, index: 0)
        Self.dispatch(encoder, presentPipeline, width: output.width, height: output.height)
        encoder.endEncoding()
    }

    /// The table of a band highlight's weights as a texture one pixel high. A new texture per
    /// table (a kilobyte), never a rewrite of the last one, which a frame still on the GPU may be reading.
    private func bandWeightsTexture(_ highlight: BandHighlight) -> MTLTexture? {
        if let cached = bandWeights, cached.weights == highlight.weights { return cached.texture }
        guard let texture = device.makeTexture2D(.r8Unorm, width: highlight.weights.count, height: 1,
                                                 usage: .shaderRead, storageMode: .shared) else { return nil }
        highlight.weights.withUnsafeBytes { bytes in
            texture.replace(region: MTLRegionMake2D(0, 0, highlight.weights.count, 1), mipmapLevel: 0,
                            withBytes: bytes.baseAddress!, bytesPerRow: highlight.weights.count)
        }
        bandWeights = (highlight.weights, texture)
        return texture
    }

    /// Allocates or reuses the 5-level half-res bloom mip chain for `width × height`.
    private func bloomPyramid(forWidth width: Int, height: Int) -> [MTLTexture]? {
        let size = SIMD2(width, height)
        if bloomOutputSize == size && !bloomMips.isEmpty { return bloomMips }
        var mips: [MTLTexture] = []
        var w = max(width / 2, 1), h = max(height / 2, 1)
        for _ in 0..<Self.bloomMipLevels {
            guard let tex = device.makeTexture2D(.rgba16Float, width: w, height: h,
                                                 usage: [.shaderRead, .shaderWrite], storageMode: .private)
            else { return nil }
            mips.append(tex)
            if w == 1 && h == 1 { break }
            w = max(w / 2, 1)
            h = max(h / 2, 1)
        }
        bloomMips = mips
        bloomOutputSize = size
        return mips
    }

    /// Encodes the Karis prefilter + downsample + tent-upsample bloom pyramid into `mips[0]`.
    private func encodeBloom(from accumulation: MTLTexture, sampleCount: Int, denoised: MTLTexture?,
                             denoisedSampleCount: Int, denoisedWeight: Float, post: Post,
                             into mips: [MTLTexture], on commandBuffer: MTLCommandBuffer) {
        var params = BloomUniforms(
            sampleCount: UInt32(clamping: max(sampleCount, 1)),
            denoisedWeight: denoisedWeight,
            denoisedSampleCount: UInt32(clamping: max(denoisedSampleCount, 1)),
            exposureScale: Float(post.exposureScale),
            threshold: Float(post.bloomThreshold),
            knee: max(Float(post.bloomThreshold) * 0.5, 0.05),
            radius: Float(post.bloomRadius)
        )
        if let encoder = commandBuffer.makeComputeCommandEncoder() {
            encoder.setComputePipelineState(bloomPrefilterPipeline)
            encoder.setTexture(accumulation, index: 0)
            encoder.setTexture(denoised ?? placeholderDenoised, index: 1)
            encoder.setTexture(mips[0], index: 2)
            encoder.setBytes(&params, length: MemoryLayout<BloomUniforms>.stride, index: 0)
            Self.dispatch(encoder, bloomPrefilterPipeline, width: mips[0].width, height: mips[0].height)
            encoder.endEncoding()
        }
        for i in 1..<mips.count {
            if let encoder = commandBuffer.makeComputeCommandEncoder() {
                encoder.setComputePipelineState(bloomDownsamplePipeline)
                encoder.setTexture(mips[i - 1], index: 0)
                encoder.setTexture(mips[i], index: 1)
                Self.dispatch(encoder, bloomDownsamplePipeline, width: mips[i].width, height: mips[i].height)
                encoder.endEncoding()
            }
        }
        for i in stride(from: mips.count - 2, through: 0, by: -1) {
            if let encoder = commandBuffer.makeComputeCommandEncoder() {
                encoder.setComputePipelineState(bloomUpsamplePipeline)
                encoder.setTexture(mips[i + 1], index: 0)
                encoder.setTexture(mips[i], index: 1)
                encoder.setBytes(&params, length: MemoryLayout<BloomUniforms>.stride, index: 0)
                Self.dispatch(encoder, bloomUpsamplePipeline, width: mips[i].width, height: mips[i].height)
                encoder.endEncoding()
            }
        }
    }

    /// Width in pixels of each thread group of the main kernel. The GPU runs a SIMD group's 32
    /// threads in lockstep, so a group is as slow as its slowest ray. With the GPU's own width
    /// (32) each SIMD group is one row of 32 pixels; 8 makes it an 8×4 block, whose rays tend to
    /// hit the same surface and finish together. Same picture, 7–17 % faster per sample
    /// (measured in step 18a; 16 was in between).
    static let sampleGroupWidth = 8

    /// One thread per pixel of a `width` × `height` area, in groups the GPU likes.
    /// dispatchThreads handles the ragged edge when the size isn't a multiple of the group size.
    private static func dispatch(_ encoder: MTLComputeCommandEncoder, _ pipeline: MTLComputePipelineState,
                                 width: Int, height: Int, groupWidth: Int? = nil) {
        let groupWidth = groupWidth ?? pipeline.threadExecutionWidth
        let groupHeight = pipeline.maxTotalThreadsPerThreadgroup / groupWidth
        encoder.dispatchThreads(
            MTLSize(width: width, height: height, depth: 1),
            threadsPerThreadgroup: MTLSize(width: groupWidth, height: groupHeight, depth: 1)
        )
    }

    /// Accumulates `samples` samples per pixel into a new accumulation image the CPU can
    /// read (the running sum, linear light; divide by `samples` for the average), and waits
    /// for the GPU. The furnace tests read it directly; `renderOffscreen` presents it.
    /// The same scene and sample count always give the same values.
    func renderAccumulation(width: Int, height: Int, samples: Int,
                            scene: SceneModel, debugView: DebugView, detailHeight: Float = 0) -> MTLTexture {
        let samples = max(samples, 1)  // zero would return a texture nothing ever wrote
        let accumulation = makeAccumulation(width: width, height: height, storageMode: .shared)
        let beamDepth: MTLTexture? = canUseBeamPrepass(scene: scene, debugView: debugView,
                                                       width: width, height: height)
            ? makeBeamDepth(width: width, height: height)
            : nil
        var encodedBeam = false
        // A few samples per command buffer, so no single GPU job runs long enough to trip
        // macOS's GPU watchdog, which cancels work that hogs the GPU for seconds.
        let samplesPerBuffer = 8
        var lastBuffer: MTLCommandBuffer?
        for first in stride(from: 0, to: samples, by: samplesPerBuffer) {
            guard let commandBuffer = commandQueue.makeCommandBuffer() else {
                fatalError("Could not create a command buffer")
            }
            if let beamDepth, !encodedBeam {
                encodeBeamPrepass(into: beamDepth, width: width, height: height,
                                  on: commandBuffer, scene: scene)
                encodedBeam = true
            }
            for index in first..<min(first + samplesPerBuffer, samples) {
                encodeSample(into: accumulation, sampleIndex: index, on: commandBuffer,
                             scene: scene, debugView: debugView, detailHeight: detailHeight,
                             beamDepth: beamDepth)
            }
            commandBuffer.commit()
            lastBuffer = commandBuffer
        }
        // One queue runs its command buffers in order, so waiting on the last waits on all.
        lastBuffer?.waitUntilCompleted()
        return accumulation
    }

    /// Renders `samples` samples per pixel into memory, without a window, and waits for the
    /// GPU to finish. The result is in `pixelFormat` (8-bit BGRA, sRGB-encoded) and readable
    /// by the CPU. The same scene and sample count always give the same image.
    func renderOffscreen(width: Int, height: Int, samples: Int = 1,
                         scene: SceneModel, debugView: DebugView, detailHeight: Float = 0) -> MTLTexture {
        let samples = max(samples, 1)
        let accumulation = renderAccumulation(width: width, height: height, samples: samples,
                                              scene: scene, debugView: debugView, detailHeight: detailHeight)
        return presentOffscreen(accumulation, samples: samples, scene: scene, debugView: debugView)
    }

    /// The picture of an accumulation image `renderAccumulation` made with `samples` samples:
    /// `renderOffscreen`'s second half, for a test that reads the accumulation too and would
    /// otherwise render the scene twice.
    func presentOffscreen(_ accumulation: MTLTexture, samples: Int, scene: SceneModel, debugView: DebugView) -> MTLTexture {
        let width = accumulation.width, height = accumulation.height
        // Shared: Apple Silicon shares memory, so the CPU can read it back.
        guard let output = device.makeTexture2D(Self.pixelFormat, width: width, height: height,
                                                usage: [.shaderWrite], storageMode: .shared),
              let commandBuffer = commandQueue.makeCommandBuffer()
        else { fatalError("Could not create an offscreen texture") }
        encodePresent(from: accumulation, sampleCount: samples, into: output,
                      on: commandBuffer, debugView: debugView, post: scene.post,
                      focusRatio: Float(scene.lens.focus))
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        return output
    }
}

/// Which kernels are being compiled right now, so a second caller can wait for the first
/// (`Renderer.compile`).
nonisolated private final class CompilesUnderWay: @unchecked Sendable {
    private let condition = NSCondition()
    private var kernels: Set<KernelList.Kernel> = []

    /// Returns once no other thread is compiling `kernel`, and marks it as being compiled here.
    func begin(_ kernel: KernelList.Kernel) {
        condition.withLock {
            while kernels.contains(kernel) { condition.wait() }
            kernels.insert(kernel)
        }
    }

    func end(_ kernel: KernelList.Kernel) {
        condition.withLock {
            kernels.remove(kernel)
            condition.broadcast()
        }
    }
}
