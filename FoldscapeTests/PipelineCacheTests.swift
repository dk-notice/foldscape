import Foundation
import Metal
import Testing
@testable import Foldscape

/// On-disk `MTLBinaryArchive` pipeline cache: persists compiled pipelines across renderer launches,
/// appends new option pipelines cleanly onto an existing archive, invalidates automatically when
/// the shader-library key changes, and recovers without crashing if an archive file is corrupted.
@Suite(.tags(.gpu))
@MainActor
struct PipelineCacheTests {
    /// A cache folder of the calling test's own, empty, with the same name in every run: macOS
    /// keeps a record of each path a binary archive was written to, and a new name per run
    /// (a UUID, until 2027-01-01) filled that small database within days (`PipelineCache`).
    private func makeTempDir(_ name: String = #function) -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "FoldscapePipelineCacheTests-\(name.prefix { $0 != "(" })", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
        return folder
    }

    @Test func roundTripsCompiledPipelinesAndInvalidatesOnKeyChange() async throws {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        // First launch: cold cache compiles presentImage + renderSample + beamPrepass and writes archive.
        let cold = Renderer(cacheDirectory: dir, cacheKey: "build-a")
        #expect(!cold.pipelineCacheLoadedFromDisk)
        // The kernels every renderer compiles when made (present, bloom, adaptive sampling). The
        // counts below are exact and start from it: as lower bounds (until 2027-01-01) these
        // alone met every one, whether or not a render's own kernels went through the cache.
        let fixed = cold.pipelineCacheMisses
        #expect(fixed > 0)
        let defaultScene = SceneModel()
        _ = cold.renderOffscreen(width: 64, height: 64, samples: 1, scene: defaultScene, debugView: .shaded)
        cold.flushPipelineCache()

        let archiveA = try #require(cold.pipelineCacheArchiveURL)
        #expect(FileManager.default.fileExists(atPath: archiveA.path))
        #expect(cold.pipelineCacheMisses == fixed + 2)  // renderSample, beamPrepass
        #expect(cold.pipelineCacheHits == 0)

        // Second launch with the same key: all three hit the binary archive with zero misses.
        let warm = Renderer(cacheDirectory: dir, cacheKey: "build-a")
        #expect(warm.pipelineCacheLoadedFromDisk)
        #expect(warm.pipelineCacheHits == fixed)
        _ = warm.renderOffscreen(width: 64, height: 64, samples: 1, scene: defaultScene, debugView: .shaded)
        #expect(warm.pipelineCacheHits == fixed + 2)
        #expect(warm.pipelineCacheMisses == 0)

        // Compiling a new option pipeline appends cleanly onto the loaded archive and persists.
        var smoothScene = defaultScene
        smoothScene.fractal.foldSmoothness = 0.08
        _ = warm.renderOffscreen(width: 64, height: 64, samples: 1, scene: smoothScene, debugView: .shaded)
        warm.flushPipelineCache()
        #expect(warm.pipelineCacheMisses == 2)  // smooth renderSample + beamPrepass

        let third = Renderer(cacheDirectory: dir, cacheKey: "build-a")
        _ = third.renderOffscreen(width: 64, height: 64, samples: 1, scene: defaultScene, debugView: .shaded)
        _ = third.renderOffscreen(width: 64, height: 64, samples: 1, scene: smoothScene, debugView: .shaded)
        #expect(third.pipelineCacheHits == fixed + 4)
        #expect(third.pipelineCacheMisses == 0)

        // New build key invalidates and deletes the old archive automatically.
        let nextBuild = Renderer(cacheDirectory: dir, cacheKey: "build-b")
        #expect(!nextBuild.pipelineCacheLoadedFromDisk)
        #expect(!FileManager.default.fileExists(atPath: archiveA.path))
        nextBuild.flushPipelineCache()
        let archiveB = try #require(nextBuild.pipelineCacheArchiveURL)
        #expect(FileManager.default.fileExists(atPath: archiveB.path))
    }

    @Test func recoversCleanlyFromCorruptArchiveFile() throws {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let corruptURL = dir.appending(path: "pipelines-corrupt-key.binarchive")
        try Data("not a valid metal binary archive".utf8).write(to: corruptURL)

        let renderer = Renderer(cacheDirectory: dir, cacheKey: "corrupt-key")
        #expect(!renderer.pipelineCacheLoadedFromDisk)
        let image = PixelImage(texture: renderer.renderOffscreen(
            width: 32, height: 32, samples: 1, scene: SceneModel(), debugView: .normals
        ))
        #expect(image.bytes.contains { $0 != 0 })
        renderer.flushPipelineCache()

        // After recovery and flush, the rebuilt archive loads cleanly on the next launch.
        let reloaded = Renderer(cacheDirectory: dir, cacheKey: "corrupt-key")
        #expect(reloaded.pipelineCacheLoadedFromDisk)
        let fixed = reloaded.pipelineCacheHits
        #expect(fixed > 0)
        _ = reloaded.renderOffscreen(width: 32, height: 32, samples: 1, scene: SceneModel(), debugView: .normals)
        #expect(reloaded.pipelineCacheHits == fixed + 1)  // the normals view's renderSample; it runs no beam prepass
        #expect(reloaded.pipelineCacheMisses == 0)
    }

    @Test func defaultDirectoryIsDisabledDuringTestsAndKeyIsDeterministic() throws {
        #expect(PipelineCache.defaultDirectory == nil)
        let device = try #require(MTLCreateSystemDefaultDevice())
        let key1 = try #require(PipelineCache.defaultCacheKey(device: device))
        let key2 = try #require(PipelineCache.defaultCacheKey(device: device))
        #expect(key1.count == 32)
        #expect(key1 == key2)
    }

    /// Background jobs compile what they need off the main thread, the beam prepass's kernel too:
    /// on a cold renderer neither a final render nor the camera probes compile while encoding,
    /// which would freeze the window. The tiled scene's probes turn the tiling off, so they need a
    /// kernel the scene itself doesn't.
    @Test func backgroundJobsNeverCompileWhileEncoding() async throws {
        var smooth = SceneModel()
        smooth.fractal.foldSmoothness = 0.08
        let ensured = Renderer(cacheDirectory: nil)
        await ensured.ensurePipeline(for: smooth.fractal)
        #expect(ensured.hasCachedPipeline(for: smooth.fractal) && !ensured.hasCachedBeamPipeline(for: smooth.fractal))
        // The Shaded view needs both: until then the window shows the last shape, and a
        // double-click is told so instead of acting on one that isn't drawn.
        #expect(ensured.hasWindowKernels(for: smooth.fractal, shaded: false)
                && !ensured.hasWindowKernels(for: smooth.fractal, shaded: true))
        await ensured.ensurePipeline(for: smooth.fractal, beam: true)
        #expect(ensured.hasCachedBeamPipeline(for: smooth.fractal))

        let rendering = Renderer(cacheDirectory: nil)
        // The pointer's probe (a scroll, a double-click) can't wait for a compile: without the
        // kernel it answers nothing, and the window's own frame has the compile under way. It
        // used to compile here and hang the app (outside review #6, 2026-12-31).
        func pointAtTheMiddle() async -> SIMD3<Double>? {
            await withCheckedContinuation { continuation in
                rendering.probeSurface(scene: smooth, imageX: 0.5, y: 0.5, pixelSize: SIMD2(64, 64)) {
                    continuation.resume(returning: $0)
                }
            }
        }
        #expect(await pointAtTheMiddle() == nil)
        #expect(rendering.compilesWhileEncoding == 0 && !rendering.hasCachedPipeline(for: smooth.fractal))
        #expect(rendering.canUseBeamPrepass(scene: smooth, debugView: .shaded, width: 64, height: 64))
        try await FinalRender(renderer: rendering, scene: smooth, width: 64, height: 64, samples: 1).run()
        #expect(rendering.compilesWhileEncoding == 0)
        #expect(rendering.hasCachedBeamPipeline(for: smooth.fractal), "the render used the beam prepass")
        #expect(await pointAtTheMiddle() != nil, "with the kernel compiled the probe finds the shape")

        var tiled = SceneModel(camera: OrbitCamera(distance: 6), fractal: FurnaceTests.box)
        tiled.fractal.warp.repeatMode = .mirror
        try #require(tiled.fractal.warp.isTiled)
        let probing = Renderer(cacheDirectory: nil)
        #expect(await probing.frameShape(scene: tiled, aspect: 1.5) != nil)
        #expect(await probing.lowestPoint(scene: tiled) != nil)
        _ = await probing.getOut(scene: tiled)
        #expect(probing.compilesWhileEncoding == 0)
    }

    /// Two background jobs that need the same kernel at once share one compile: several presets
    /// share a kernel, the Studio Drawer asks for them all together, and a compile takes seconds.
    @Test func jobsWantingTheSameKernelAtOnceCompileItOnce() async throws {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        var smooth = SceneModel()
        smooth.fractal.foldSmoothness = 0.08
        let renderer = Renderer(cacheDirectory: dir, cacheKey: "build-a")
        // Before the folder goes: a flush still under way would be writing into it.
        defer { renderer.flushPipelineCache() }
        let before = renderer.pipelineCacheMisses
        async let first: Void = renderer.ensurePipeline(for: smooth.fractal)
        async let second: Void = renderer.ensurePipeline(for: smooth.fractal)
        _ = await (first, second)
        #expect(renderer.hasCachedPipeline(for: smooth.fractal))
        #expect(renderer.pipelineCacheMisses - before == 1)
    }

    /// Bug fix (2026-12-24): the window asks urgently for a kernel a thumbnail already queued at
    /// normal priority. It joins that compile, and its urgency must move the compile ahead of the
    /// others waiting; it used to be dropped.
    @Test func anUrgentRequestRaisesTheQueuedCompileItJoins() async throws {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        // Held, the compile stays queued long enough to look at. A queue of this renderer's
        // own: holding the shared one (until 2027-01-01) held every other suite's compiles.
        let queue = OperationQueue()
        queue.isSuspended = true
        defer { queue.isSuspended = false }
        let renderer = Renderer(cacheDirectory: dir, cacheKey: "build-a", compileQueue: queue)
        // Before the folder goes (the `defer` above runs after this one): a flush still under
        // way would be writing into it.
        defer { renderer.flushPipelineCache() }
        let fractal = SceneModel().fractal
        func settles(_ priority: Operation.QueuePriority) async -> Bool {
            let deadline = ContinuousClock.now + .seconds(10)
            while renderer.compilePriority(for: fractal) != priority, ContinuousClock.now < deadline { await Task.yield() }
            return renderer.compilePriority(for: fractal) == priority
        }
        let thumbnail = Task { await renderer.ensurePipeline(for: fractal) }
        #expect(await settles(.normal))
        let window = Task { await renderer.ensurePipeline(for: fractal, urgent: true) }
        #expect(await settles(.veryHigh))
        queue.isSuspended = false
        _ = await (thumbnail.value, window.value)
        #expect(renderer.hasCachedPipeline(for: fractal))
        #expect(renderer.compilePriority(for: fractal) == nil)
    }

    /// Metal's `serialize(to:)` crashes (a bad access, no error thrown) when the folder it is
    /// writing into is deleted meanwhile: seen 2026-12-24 as a full test run that lost 111 tests,
    /// when a test's cleanup removed its folder under a delayed flush, and reproduced in a
    /// program of its own on the first try. So a flush never writes inside the cache folder,
    /// which a test, a cache cleaner or the user may remove at any moment.
    @Test func aCacheFolderDeletedDuringAFlushDoesNotCrash() throws {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let library = try #require(device.makeDefaultLibrary())
        let names = ["presentImage", "bloomPrefilter", "bloomDownsample", "bloomUpsample",
                     "clearAdaptiveBlocks", "evaluateAdaptiveBlocks", "normalizeAdaptiveAccumulation"]
        let functions = try names.map { try #require(library.makeFunction(name: $0)) }
        for round in 0..<12 {
            let dir = makeTempDir("aCacheFolderDeletedDuringAFlush-\(round)")
            let cache = try #require(PipelineCache(device: device, directory: dir, cacheKey: "vanishing"))
            for function in functions { _ = try cache.makeComputePipelineState(function: function) }
            // The delete lands before, during or after the write, a different moment each round.
            let deleting = Thread {
                usleep(UInt32(round) * 150)
                try? FileManager.default.removeItem(at: dir)
            }
            deleting.start()
            cache.flushNow()
            while !deleting.isFinished { usleep(200) }
            try? FileManager.default.removeItem(at: dir)
        }
    }

    /// An archive at its size ceiling records nothing more, so the next launch starts a fresh one:
    /// what that launch compiles is stored again instead of compiling at every launch for ever.
    @Test func aFullArchiveIsStartedAfresh() throws {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let device = try #require(MTLCreateSystemDefaultDevice())
        let library = try #require(device.makeDefaultLibrary())
        let old = try #require(library.makeFunction(name: "presentImage"))
        let new = try #require(library.makeFunction(name: "clearAdaptiveBlocks"))

        let filling = try #require(PipelineCache(device: device, directory: dir, cacheKey: "full"))
        _ = try filling.makeComputePipelineState(function: old)
        filling.flushNow()
        #expect(FileManager.default.fileExists(atPath: filling.archiveURL.path))

        // A ceiling of one byte: the archive just written is over it.
        let full = try #require(PipelineCache(device: device, directory: dir, cacheKey: "full", maxArchiveBytes: 1))
        #expect(!full.loadedFromDisk)
        _ = try full.makeComputePipelineState(function: new)
        full.flushNow()

        let next = try #require(PipelineCache(device: device, directory: dir, cacheKey: "full"))
        _ = try next.makeComputePipelineState(function: new)
        #expect(next.hits == 1 && next.misses == 0, "the newly used pipeline was recorded")
        _ = try next.makeComputePipelineState(function: old)
        #expect(next.misses == 1, "the old archive's entries are gone")
    }

    /// A kernel compile that fails once (Apple's compiler process died mid-compile) is tried
    /// again instead of stopping the app; one that fails twice still reports its failure.
    @Test func aFailedCompileIsTriedOnceMore() throws {
        struct CompilerDied: Error {}
        var tries = 0
        let built = try Renderer.tryingTwice { () throws -> String in
            tries += 1
            if tries == 1 { throw CompilerDied() }
            return "kernel"
        }
        #expect(built == "kernel" && tries == 2)

        tries = 0
        #expect(throws: CompilerDied.self) {
            try Renderer.tryingTwice { () throws -> String in
                tries += 1
                throw CompilerDied()
            }
        }
        #expect(tries == 2)
    }
}
