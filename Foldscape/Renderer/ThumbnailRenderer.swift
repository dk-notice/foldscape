import CoreGraphics
import Foundation
import Metal
import simd

/// Renders Retina preview thumbnails (224 × 168, progressive 4 → 16 raw samples, Retina-scale
/// marcher detail) for the Studio Drawer (`Presets`, `Forms`, 3×3 `Vary` grid) and bottom `Pins` strip.
///
/// Shares the window's `Renderer` (so compiled pipelines are reused) and is created only by
/// `MetalViewport` (`AGENTS.md`, Architecture).
///
/// Designed never to stall viewport orbiting or leak GPU memory:
/// - **Serialized & draft-first:** one thumbnail renders at a time; queued `.draft` requests jump
///   ahead of `.refined` requests so every visible tile paints fast at 4 samples before quiet
///   background refinement to 16 samples, and cancelled SwiftUI tasks drop out immediately.
/// - **Yields to interaction:** pauses before each GPU chunk while `shouldYield()` is true
///   (viewport orbiting/previewing, timeline playing, or final render running).
/// - **Background pipeline compile:** compiles uncached pipelines off the main thread
///   (`Renderer.ensurePipeline`) before waiting for the render slot, so several compile at once
///   and the slot is held only for GPU work. A compile under way is not cancelled with its
///   request: it finishes and the pipeline is kept.
/// - **Bounded resources:** reuses a single pair of small scratch textures (~753 KB at 224 × 168)
///   and caps its in-memory `CGImage` LRU cache at `maxCacheEntries`, evicting superseded drafts
///   once a refined thumbnail lands.
final class ThumbnailRenderer {
    enum Priority: Equatable {
        /// Fast initial pass so every visible tile paints immediately.
        case draft
        /// Background refinement pass that yields to any waiting `.draft` request.
        case refined
    }

    static let defaultSize = SIMD2<Int>(224, 168)
    static let draftSamples = 4
    static let defaultSamples = 16
    /// Reference vertical pixel count passed as `FrameUniforms.detailHeight` so rays march into
    /// fine cavities/creases, compute crisp normals, launch bounces at Retina lift-off, and preserve
    /// glitter smoothing and water ripples just like the live Retina viewport.
    static let detailHeight: Float = 1440
    /// Samples per command buffer: 4 samples at 224 × 168 finishes in a few milliseconds on Apple
    /// Silicon, leaving plenty of room for viewport frames to slot in between chunks.
    private static let samplesPerChunk = 4
    private static let maxCacheEntries = 160

    private let renderer: Renderer
    private let shouldYield: () -> Bool
    private let yieldPollInterval: Duration

    /// Reused scratch textures for the current thumbnail size (never allocated per thumbnail).
    private var accumulation: MTLTexture?
    private var output: MTLTexture?
    private var scratchSize = SIMD2<Int>.zero

    /// Serial queue of callers waiting for the single render slot (`.draft` runs ahead of `.refined`).
    private var isBusy = false
    private var waiters: [(id: UUID, priority: Priority, continuation: CheckedContinuation<Bool, Never>)] = []

    /// Bounded LRU cache of rendered thumbnails (most recently used at the end).
    private struct CacheKey: Equatable {
        var scene: SceneModel
        var size: SIMD2<Int>
        var samples: Int
    }
    private var cache: [(key: CacheKey, image: CGImage)] = []

    init(
        renderer: Renderer,
        yieldPollInterval: Duration = .milliseconds(50),
        shouldYield: @escaping () -> Bool = { false }
    ) {
        self.renderer = renderer
        self.yieldPollInterval = yieldPollInterval
        self.shouldYield = shouldYield
    }

    isolated deinit {
        for waiter in waiters {
            waiter.continuation.resume(returning: false)
        }
        waiters.removeAll()
    }

    /// Synchronous cache lookup so views can display already-rendered thumbnails immediately
    /// without flickering, and clear stale images when a new uncached scene is queued.
    func cached(scene: SceneModel, size: SIMD2<Int> = defaultSize,
                samples: Int = defaultSamples) -> CGImage? {
        let key = CacheKey(scene: scene, size: SIMD2(max(size.x, 1), max(size.y, 1)), samples: max(samples, 1))
        return cachedImage(for: key)
    }

    /// Returns a cached thumbnail immediately if available, or renders one asynchronously.
    /// Returns nil if cancelled or if the GPU failed.
    func render(scene: SceneModel, size: SIMD2<Int> = defaultSize,
                samples: Int = defaultSamples, priority: Priority = .refined) async -> CGImage? {
        let clampedSize = SIMD2(max(size.x, 1), max(size.y, 1))
        let clampedSamples = max(samples, 1)
        let key = CacheKey(scene: scene, size: clampedSize, samples: clampedSamples)
        if let cached = cachedImage(for: key) { return cached }
        guard !Task.isCancelled else { return nil }

        // Compile the pipeline off the main thread if this preset uses an uncached option set,
        // before queueing for the render slot: compiles take seconds and run several at a time,
        // so a thumbnail whose kernel is ready is never held up behind one still compiling.
        await renderer.ensurePipeline(for: scene.fractal)
        guard !Task.isCancelled else { return nil }

        guard await acquireSlot(priority: priority) else { return nil }
        defer { releaseSlot() }

        // Check cache again in case an identical request finished while we waited.
        if let cached = cachedImage(for: key) { return cached }
        guard !Task.isCancelled else { return nil }

        // Wait until the viewport isn't actively orbiting/playing before submitting GPU work.
        guard await waitUntilViewportIdle() else { return nil }

        guard let (accum, out) = ensureScratchTextures(size: clampedSize) else { return nil }

        // Render in small sample chunks so cancellation and viewport interaction stay immediate.
        for first in stride(from: 0, to: clampedSamples, by: Self.samplesPerChunk) {
            guard await waitUntilViewportIdle() else { return nil }
            guard let commandBuffer = renderer.commandQueue.makeCommandBuffer() else { return nil }
            let end = min(first + Self.samplesPerChunk, clampedSamples)
            for sampleIndex in first..<end {
                renderer.encodeSample(into: accum, sampleIndex: sampleIndex, on: commandBuffer,
                                      scene: scene, debugView: .shaded, detailHeight: Self.detailHeight)
            }
            if end == clampedSamples {
                renderer.encodePresent(from: accum, sampleCount: clampedSamples, into: out,
                                       on: commandBuffer, debugView: .shaded, post: scene.post,
                                       focusRatio: Float(scene.lens.focus))
            }
            let succeeded = await commandBuffer.commitAndWait().error == nil
            guard succeeded, !Task.isCancelled else { return nil }
        }

        // Copy the ~150 KB pixel buffer out synchronously before releasing the shared output
        // texture to the next waiter, then wrap into a CGImage off the main thread.
        let bytesPerRow = clampedSize.x * 4
        var pixels = Data(count: bytesPerRow * clampedSize.y)
        pixels.withUnsafeMutableBytes { buffer in
            out.getBytes(buffer.baseAddress!, bytesPerRow: bytesPerRow,
                         from: MTLRegionMake2D(0, 0, clampedSize.x, clampedSize.y), mipmapLevel: 0)
        }
        guard let image = await Self.makeImage(from: pixels, width: clampedSize.x, height: clampedSize.y) else {
            return nil
        }
        storeInCache(image, for: key)
        return image
    }

    /// Drops cached thumbnails and releases GPU scratch textures when idle.
    func clearCache() {
        cache.removeAll()
        if !isBusy {
            accumulation = nil
            output = nil
            scratchSize = .zero
        }
    }

    /// Number of entries currently in the LRU cache (for tests).
    var cachedCount: Int { cache.count }

    /// Number of callers currently queued behind an active render (for tests).
    var queuedCount: Int { waiters.count }

    // MARK: Serialization & yielding

    private func acquireSlot(priority: Priority) async -> Bool {
        guard !Task.isCancelled else { return false }
        if !isBusy {
            isBusy = true
            return true
        }
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(returning: false)
                    return
                }
                waiters.append((id, priority, continuation))
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancelWaiter(id: id)
            }
        }
    }

    private func cancelWaiter(id: UUID) {
        guard let index = waiters.firstIndex(where: { $0.id == id }) else { return }
        let waiter = waiters.remove(at: index)
        waiter.continuation.resume(returning: false)
    }

    private func releaseSlot() {
        if !waiters.isEmpty {
            let nextIndex = waiters.firstIndex(where: { $0.priority == .draft }) ?? 0
            let next = waiters.remove(at: nextIndex)
            next.continuation.resume(returning: true)
        } else {
            isBusy = false
        }
    }

    /// Sleeps in short cancellable steps while the viewport is busy orbiting or playing.
    private func waitUntilViewportIdle() async -> Bool {
        while shouldYield() {
            guard !Task.isCancelled else { return false }
            do {
                try await Task.sleep(for: yieldPollInterval)
            } catch {
                return false
            }
        }
        return !Task.isCancelled
    }

    // MARK: Scratch textures & GPU helpers

    private func ensureScratchTextures(size: SIMD2<Int>) -> (MTLTexture, MTLTexture)? {
        if scratchSize == size, let accumulation, let output {
            return (accumulation, output)
        }
        guard let accum = renderer.makeAccumulationIfPossible(width: size.x, height: size.y, storageMode: .private),
              let out = renderer.device.makeTexture2D(Renderer.pixelFormat, width: size.x, height: size.y,
                                                      usage: [.shaderWrite], storageMode: .shared)
        else { return nil }
        accumulation = accum
        output = out
        scratchSize = size
        return (accum, out)
    }

    @concurrent
    nonisolated private static func makeImage(from data: Data, width: Int, height: Int) async -> CGImage? {
        let bytesPerRow = width * 4
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
        guard let provider = CGDataProvider(data: data as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: bytesPerRow, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: bitmapInfo), provider: provider,
                       decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    // MARK: LRU cache

    private func cachedImage(for key: CacheKey) -> CGImage? {
        guard let index = cache.firstIndex(where: { $0.key == key }) else { return nil }
        let entry = cache.remove(at: index)
        cache.append(entry)
        return entry.image
    }

    private func storeInCache(_ image: CGImage, for key: CacheKey) {
        // Don't let an older lower-sample draft crowd out an already-cached refined render.
        if cache.contains(where: {
            $0.key.scene == key.scene && $0.key.size == key.size && $0.key.samples > key.samples
        }) {
            return
        }
        // Remove any exact match and any superseded lower-sample draft for the same scene and size.
        cache.removeAll {
            $0.key.scene == key.scene && $0.key.size == key.size && $0.key.samples <= key.samples
        }
        cache.append((key, image))
        if cache.count > Self.maxCacheEntries {
            cache.removeFirst(cache.count - Self.maxCacheEntries)
        }
    }
}
