import Metal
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
    /// The present pass has no function constants, so one pipeline serves every scene.
    private let presentPipeline: MTLComputePipelineState
    /// One compiled kernel per (iteration count, plane count), because both are function
    /// constants: 21 × 6 = 126 of them, and as many again for each of fold repeats, the
    /// megastructure options, box/sphere folds, smooth folding, cutout, and 4D slice, built only once used. Built the first time a combination is drawn (a short
    /// pause), or ahead of time by `buildAllPipelinesInBackground`, then reused.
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

    init() {
        // No Metal means no app, so failing loudly beats limping on with a blank window.
        guard let device = MTLCreateSystemDefaultDevice() else { fatalError("Metal is not available") }
        guard let queue = device.makeCommandQueue() else { fatalError("Could not create a command queue") }
        // The default library holds every .metal file compiled into the app.
        guard let library = device.makeDefaultLibrary() else { fatalError("No shader library in the app") }
        self.device = device
        self.library = library
        commandQueue = queue
        do {
            guard let present = library.makeFunction(name: "presentImage") else { throw RendererError.missingFunction }
            presentPipeline = try device.makeComputePipelineState(function: present)
        } catch {
            fatalError("Could not build the present pipeline: \(error)")
        }
    }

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

    /// The kernel compiled for these counts, from the cache or built now.
    private func pipeline(_ key: PipelineKey, warmSiblings: Bool = true) -> MTLComputePipelineState {
        if warmSiblings && key.hasOptions { buildSiblingsInBackground(of: key) }
        if let cached = pipelines[key] { return cached }
        let built = Self.makePipeline(key, library: library, device: device)
        pipelines[key] = built
        return built
    }

    /// Ensures the pipeline for `fractal` is compiled off the main thread before encoding,
    /// so background jobs (like thumbnails) never stall the window with a synchronous compile.
    func ensurePipeline(for fractal: Fractal) async {
        let key = PipelineKey(for: fractal)
        guard pipelines[key] == nil else { return }
        let built = await Self.makePipelineInBackground(key, library: library, device: device)
        if pipelines[key] == nil { pipelines[key] = built }
    }

    /// Option sets (plane count, repeat, extended, box/sphere folds, smooth folding, cutout, 4D slice) whose 21 iteration kernels are built or being built.
    private var builtSiblings: Set<PipelineKey> = []
    private var backgroundBuildTasks: [Int: Task<Void, Never>] = [:]
    private var nextBackgroundBuildID = 0

    /// The kernels for one plane count and set of options, every iteration count, off the main
    /// thread: started the first time a shape with fold passes above 1, a megastructure
    /// option, a box or sphere fold, smooth folding, a cutout, or 4D slice is drawn. Few shapes use those, so they aren't built at launch: each option
    /// would double the 126.
    private func buildSiblingsInBackground(of key: PipelineKey) {
        var family = key
        family.iterations = 0
        guard builtSiblings.insert(family).inserted else { return }
        let ordered = key.siblings.sorted {
            abs($0.iterations - key.iterations) < abs($1.iterations - key.iterations)
        }
        buildInBackground(ordered)
    }

    /// True when sibling iteration kernels have been queued for `fractal`'s option family (for tests).
    func hasStartedSiblings(for fractal: Fractal) -> Bool {
        var family = PipelineKey(for: fractal)
        family.iterations = 0
        return builtSiblings.contains(family)
    }

    /// True when the exact compiled kernel for `fractal` is already in cache (for tests).
    func hasCachedPipeline(for fractal: Fractal) -> Bool {
        pipelines[PipelineKey(for: fractal)] != nil
    }

    /// Waits for all in-flight background pipeline builds to finish (for tests).
    func waitForBackgroundPipelines() async {
        while !backgroundBuildTasks.isEmpty {
            let tasks = Array(backgroundBuildTasks.values)
            for task in tasks { await task.value }
        }
    }

    /// Builds the kernel for every plain combination the model allows, off the main thread,
    /// starting with the launch scene's own sibling family (e.g. `foldsRepeat = true` for the
    /// default icosahedral scene) ordered nearest to its iteration count, then the plain 1-pass
    /// plane counts nearest to it. Already-compiled keys are skipped before compiling.
    func buildAllPipelinesInBackground(startingWith current: PipelineKey) {
        var keys: [PipelineKey] = []
        if current.hasOptions {
            var family = current
            family.iterations = 0
            if builtSiblings.insert(family).inserted {
                keys.append(contentsOf: current.siblings.sorted {
                    abs($0.iterations - current.iterations) < abs($1.iterations - current.iterations)
                })
            }
        }
        let planeCounts = Fractal.planeCountRange.sorted { abs($0 - current.planeCount) < abs($1 - current.planeCount) }
        for planeCount in planeCounts {
            keys.append(contentsOf: Fractal.iterationRange.sorted {
                abs($0 - current.iterations) < abs($1 - current.iterations)
            }.map { PipelineKey(iterations: $0, planeCount: planeCount) })
        }
        buildInBackground(keys)
    }

    /// Builds `keys` in order, each off the main thread; skips any key already in the cache before
    /// compiling so foreground and background work never compile the same pipeline twice.
    private func buildInBackground(_ keys: [PipelineKey]) {
        let library = library, device = device
        nextBackgroundBuildID += 1
        let id = nextBackgroundBuildID
        let task = Task(priority: .utility) { [weak self] in
            defer { self?.backgroundBuildTasks.removeValue(forKey: id) }
            for key in keys {
                guard let self else { return }
                if pipelines[key] != nil { continue }
                let built = await Self.makePipelineInBackground(key, library: library, device: device)
                if pipelines[key] == nil { pipelines[key] = built }
            }
        }
        backgroundBuildTasks[id] = task
    }

    @concurrent
    nonisolated private static func makePipelineInBackground(_ key: PipelineKey, library: MTLLibrary,
                                                             device: MTLDevice) async -> MTLComputePipelineState {
        makePipeline(key, library: library, device: device)
    }

    nonisolated private static func makePipeline(_ key: PipelineKey, library: MTLLibrary,
                                                 device: MTLDevice) -> MTLComputePipelineState {
        do {
            let function = try library.makeFunction(name: "renderSample", constantValues: key.constantValues)
            return try device.makeComputePipelineState(function: function)
        } catch {
            fatalError("Could not build the render pipeline for \(key): \(error)")
        }
    }

    /// The coarse beam-prepass kernel for these constants, compiled lazily on first use.
    private func beamPipeline(_ key: PipelineKey) -> MTLComputePipelineState {
        if let cached = beamPipelines[key] { return cached }
        let built = Self.makeBeamPipeline(key, library: library, device: device)
        beamPipelines[key] = built
        return built
    }

    nonisolated private static func makeBeamPipeline(_ key: PipelineKey, library: MTLLibrary,
                                                     device: MTLDevice) -> MTLComputePipelineState {
        do {
            let function = try library.makeFunction(name: "beamPrepass", constantValues: key.constantValues)
            return try device.makeComputePipelineState(function: function)
        } catch {
            fatalError("Could not build the beam prepass pipeline for \(key): \(error)")
        }
    }

    /// True when the conservative coarse beam prepass is safe and worthwhile for this render:
    /// shaded pinhole views large enough to amortize the pass, with no glow (which integrates
    /// empty-space steps), no sphere fold (whose running derivative is approximate), and no
    /// Space Warp `Tile` repeat (whose distance field jumps discontinuously across cell seams,
    /// so a cone spanning a seam cannot bound corner rays from the centre ray alone).
    func canUseBeamPrepass(scene: SceneModel, debugView: DebugView, width: Int, height: Int,
                           camera: CameraUniforms? = nil) -> Bool {
        guard debugView == .shaded, width >= 64, height >= 64 else { return false }
        guard scene.post.glow.sampledSize == 0 else { return false }
        if let camera {
            guard camera.lensRadius <= 0 else { return false }
        } else {
            guard scene.lens.aperture <= 0 else { return false }
        }
        let hasSphereFold = scene.fractal.sphereFold
            || (scene.fractal.schedule.isEnabled && scene.fractal.schedule.sphereFold)
        let hasTiledRepeat = scene.fractal.warp.repeatMode == .tile
            && scene.fractal.warp.repeatAxisMask != 0
        return !hasSphereFold && !hasTiledRepeat
    }

    /// Allocates a coarse beam-depth texture sized for a `width × height` render.
    func makeBeamDepth(width: Int, height: Int) -> MTLTexture? {
        let bw = max((width + Self.beamBlockSize - 1) / Self.beamBlockSize, 1)
        let bh = max((height + Self.beamBlockSize - 1) / Self.beamBlockSize, 1)
        return device.makeTexture2D(.r32Float, width: bw, height: bh,
                                    usage: [.shaderRead, .shaderWrite], storageMode: .private)
    }

    /// Encodes the conservative coarse beam prepass into `beamDepth` for a `width × height` render.
    func encodeBeamPrepass(into beamDepth: MTLTexture, width: Int, height: Int,
                           on commandBuffer: MTLCommandBuffer, scene: SceneModel,
                           camera: CameraUniforms? = nil) {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        var frame = FrameUniforms(
            resolution: simd_uint2(UInt32(width), UInt32(height)),
            sampleIndex: 0,
            randomOffset: 0,
            jitter: SIMD2(-1, -1),
            debugView: .shaded,
            writesGuides: 0,
            tileOrigin: simd_uint2(0, 0),
            glowSize: 0,
            detailHeight: 0,
            beamBlockSize: UInt32(Self.beamBlockSize)
        )
        let aspect = Double(width) / Double(height)
        var cameraUniforms = camera ?? CameraUniforms(scene.camera, lens: scene.lens, aspect: aspect)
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
    private lazy var placeholderBeamDepth: MTLTexture = {
        guard let texture = device.makeTexture2D(.r32Float, width: 1, height: 1, usage: .shaderRead) else {
            fatalError("Could not create a placeholder beam texture")
        }
        return texture
    }()

    private func makePlaceholder(usage: MTLTextureUsage) -> MTLTexture {
        guard let texture = device.makeTexture2D(.rgba16Float, width: 1, height: 1, usage: usage) else {
            fatalError("Could not create a placeholder texture")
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
                      warmSiblings: Bool = true, beamDepth: MTLTexture? = nil) {
        let tile = tile ?? MTLRegionMake2D(0, 0, accumulation.width, accumulation.height)
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        var frame = FrameUniforms(
            resolution: simd_uint2(UInt32(accumulation.width), UInt32(accumulation.height)),
            sampleIndex: UInt32(clamping: sampleIndex),
            randomOffset: UInt32(truncatingIfNeeded: randomOffset),
            jitter: jitter ?? SIMD2(-1, -1),  // below 0: the per-pixel random spread
            debugView: debugView,
            writesGuides: guides == nil ? 0 : 1,
            tileOrigin: simd_uint2(UInt32(tile.origin.x), UInt32(tile.origin.y)),
            glowSize: Float(scene.post.glow.sampledSize),
            detailHeight: detailHeight.isFinite && detailHeight > 0 ? detailHeight : 0,
            beamBlockSize: beamDepth == nil ? 0 : UInt32(Self.beamBlockSize)
        )
        // `SettingReachesGPUTests.sent` builds these uniforms the same way: a new one goes there too.
        let aspect = Double(accumulation.width) / Double(accumulation.height)
        var cameraUniforms = camera ?? CameraUniforms(scene.camera, lens: scene.lens, aspect: aspect)
        // The motion guide uses only the previous camera's pinhole projection; the lens is irrelevant there.
        var previousCameraUniforms = CameraUniforms(previousCamera ?? scene.camera, lens: scene.lens, aspect: aspect)
        var fractalUniforms = FractalUniforms(scene.fractal, placement: scene.placement)
        var lightingUniforms = LightingUniforms(scene)
        var materialUniforms = MaterialUniforms(scene.material)

        let renderPipeline = pipeline(PipelineKey(for: scene.fractal), warmSiblings: warmSiblings)
        encoder.setComputePipelineState(renderPipeline)
        encoder.setTexture(accumulation, index: 0)
        encoder.setTexture(guides?.depth ?? placeholderGuide, index: 1)
        encoder.setTexture(guides?.motion ?? placeholderGuide, index: 2)
        encoder.setTexture(guides?.normal ?? placeholderGuide, index: 3)
        encoder.setTexture(guides?.albedo ?? placeholderGuide, index: 4)
        encoder.setTexture(guides?.specularAlbedo ?? placeholderGuide, index: 5)
        encoder.setTexture(guides?.roughness ?? placeholderGuide, index: 6)
        encoder.setTexture(beamDepth ?? placeholderBeamDepth, index: 7)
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
                       mode: PresentOutput = .picture, glowJitterOffset: SIMD2<Float> = .zero) {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }
        // `SettingReachesGPUTests.sent` builds these uniforms the same way: a new one goes there too.
        var present = PresentUniforms(sampleCount: sampleCount, debugView: debugView,
                                      denoisedWeight: denoised == nil ? 0 : denoisedWeight,
                                      denoisedSampleCount: denoisedSampleCount, post: post, headroom: headroom,
                                      output: mode, height: output.height, glowJitterOffset: glowJitterOffset)
        encoder.setComputePipelineState(presentPipeline)
        encoder.setTexture(accumulation, index: 0)
        encoder.setTexture(output, index: 1)
        encoder.setTexture(denoised ?? placeholderDenoised, index: 2)
        encoder.setBytes(&present, length: MemoryLayout<PresentUniforms>.stride, index: 0)
        Self.dispatch(encoder, presentPipeline, width: output.width, height: output.height)
        encoder.endEncoding()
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
                            scene: SceneModel, debugView: DebugView, detailHeight: Float = 0,
                            warmSiblings: Bool = true) -> MTLTexture {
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
                             warmSiblings: warmSiblings, beamDepth: beamDepth)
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
                         scene: SceneModel, debugView: DebugView, detailHeight: Float = 0,
                         warmSiblings: Bool = true) -> MTLTexture {
        let samples = max(samples, 1)
        let accumulation = renderAccumulation(width: width, height: height, samples: samples,
                                              scene: scene, debugView: debugView, detailHeight: detailHeight,
                                              warmSiblings: warmSiblings)
        // Shared: Apple Silicon shares memory, so the CPU can read it back.
        guard let output = device.makeTexture2D(Self.pixelFormat, width: width, height: height,
                                                usage: [.shaderWrite], storageMode: .shared),
              let commandBuffer = commandQueue.makeCommandBuffer()
        else { fatalError("Could not create an offscreen texture") }
        encodePresent(from: accumulation, sampleCount: samples, into: output,
                      on: commandBuffer, debugView: debugView, post: scene.post)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        return output
    }
}
