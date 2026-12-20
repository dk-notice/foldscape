import CoreGraphics
import Foundation
import Testing
@testable import Foldscape

/// Background thumbnail rendering (`ThumbnailRenderer`): produces Retina-sharp thumbnails that
/// agree with full-resolution renders on fine/emissive presets, caches repeated requests, cancels
/// queued callers cleanly, and yields while the viewport is busy.
@Suite(.tags(.gpu))
@MainActor
struct ThumbnailRendererTests {
    @Test func rendersDefaultThumbnailAndCachesIt() async throws {
        let thumbs = ThumbnailRenderer(renderer: ReferenceImageTests.renderer)
        let scene = SceneModel()
        #expect(thumbs.cached(scene: scene) == nil)
        let first = try #require(await thumbs.render(scene: scene))
        #expect(first.width == ThumbnailRenderer.defaultSize.x)
        #expect(first.height == ThumbnailRenderer.defaultSize.y)
        #expect(thumbs.cachedCount == 1)
        #expect(thumbs.cached(scene: scene) != nil)

        // Second identical request hits the cache immediately.
        let second = try #require(await thumbs.render(scene: scene))
        #expect(second.width == first.width && second.height == first.height)
        #expect(thumbs.cachedCount == 1)

        // A different scene renders a fresh entry.
        var other = scene
        other.lighting.colours = .warm
        let third = try #require(await thumbs.render(scene: other))
        #expect(third.width == ThumbnailRenderer.defaultSize.x)
        #expect(thumbs.cachedCount == 2)

        thumbs.clearCache()
        #expect(thumbs.cachedCount == 0)
        #expect(thumbs.cached(scene: scene) == nil)
    }

    /// Bug fix (2026-12-17): thumbnails must march with Retina-scale `detailHeight` so fine
    /// cavities, filigree, and emissive bounce match a high-resolution render instead of stopping
    /// early on an inflated outer shell. Compares `ThumbnailRenderer`'s output directly against an
    /// untouched standard high-resolution render (`896 × 672`, `detailHeight = 0`, shrunk 4×) and
    /// verifies that it stays far closer than a coarse thumbnail without `detailHeight`.
    @Test func thumbnailMatchesHighResReferenceOnFineAndEmissivePresets() async throws {
        let renderer = ReferenceImageTests.renderer
        let thumbs = ThumbnailRenderer(renderer: renderer)
        let size = ThumbnailRenderer.defaultSize

        // Obsidian Geode: coarse marching stops outside its glowing ember cavities and turns the
        // specimen cool grey-blue; Retina detailHeight keeps the warm copper-brown ember look.
        let geode = try SceneModel.builtInPreset("Obsidian Geode")
        let geodeThumbImage = try #require(await thumbs.render(scene: geode))
        let geodeThumb = try #require(PixelImage(image: geodeThumbImage))
        let geodeHighRes = PixelImage(texture: renderer.renderOffscreen(
            width: size.x * 4, height: size.y * 4, samples: 64, scene: geode, debugView: .shaded
        )).shrunk(by: 4)
        let geodeCoarse = PixelImage(texture: renderer.renderOffscreen(
            width: size.x, height: size.y, samples: ThumbnailRenderer.defaultSamples,
            scene: geode, debugView: .shaded, detailHeight: 0
        ))

        let geodeThumbWarmth = Self.shapeRedMinusBlue(geodeThumb)
        let geodeRefWarmth = Self.shapeRedMinusBlue(geodeHighRes)
        let geodeCoarseWarmth = Self.shapeRedMinusBlue(geodeCoarse)
        #expect(geodeRefWarmth > 15, "High-res Obsidian Geode reference should read warm (R−B = \(geodeRefWarmth))")
        #expect(geodeThumbWarmth > 15, "Obsidian Geode thumbnail should preserve warm ember glow (R−B = \(geodeThumbWarmth), coarse was \(geodeCoarseWarmth))")
        #expect(abs(geodeThumbWarmth - geodeRefWarmth) < abs(geodeCoarseWarmth - geodeRefWarmth),
                "Retina-detail thumbnail warmth (\(geodeThumbWarmth)) should beat coarse marching (\(geodeCoarseWarmth)) vs reference (\(geodeRefWarmth))")

        // Ivory Radiolarian: 13-iteration filigree shifts strongly in brightness/structure when
        // rays stop at thumbnail pixel width instead of Retina scale.
        let radiolarian = try SceneModel.builtInPreset("Ivory Radiolarian")
        let radThumbImage = try #require(await thumbs.render(scene: radiolarian))
        let radThumb = try #require(PixelImage(image: radThumbImage))
        let radHighRes = PixelImage(texture: renderer.renderOffscreen(
            width: size.x * 4, height: size.y * 4, samples: 48, scene: radiolarian, debugView: .shaded
        )).shrunk(by: 4)
        let radCoarse = PixelImage(texture: renderer.renderOffscreen(
            width: size.x, height: size.y, samples: ThumbnailRenderer.defaultSamples,
            scene: radiolarian, debugView: .shaded, detailHeight: 0
        ))

        let radThumbError = ImageComparison(radThumb, radHighRes).meanDifference
        let radCoarseError = ImageComparison(radCoarse, radHighRes).meanDifference
        #expect(radThumbError < 6.0, "Ivory Radiolarian thumbnail should closely match high-res reference (mean diff \(radThumbError))")
        #expect(radThumbError < radCoarseError * 0.6,
                "Retina-detail thumbnail error (\(radThumbError)) should be much lower than coarse marching (\(radCoarseError))")
    }

    @Test func yieldsWhileViewportIsBusyAndResumesOnceIdle() async throws {
        var busy = true
        var yieldChecks = 0
        var secondYieldContinuation: CheckedContinuation<Bool, Never>?
        var timeout: DispatchWorkItem?
        func resumeWaiter(_ ok: Bool) {
            guard let continuation = secondYieldContinuation else { return }
            secondYieldContinuation = nil
            timeout?.cancel()
            timeout = nil
            continuation.resume(returning: ok)
        }
        // Start the safeguard timer only once the first poll runs, so time spent waiting behind
        // slower GPU tests on the main thread under Metal validation doesn't trigger a false timeout.
        func startPollTimeoutIfNeeded() {
            guard timeout == nil, secondYieldContinuation != nil else { return }
            let work = DispatchWorkItem { resumeWaiter(false) }
            timeout = work
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(120), execute: work)
        }
        let thumbs = ThumbnailRenderer(
            renderer: ReferenceImageTests.renderer,
            yieldPollInterval: .milliseconds(10),
            shouldYield: {
                yieldChecks += 1
                if yieldChecks == 1 { startPollTimeoutIfNeeded() }
                if yieldChecks >= 2 { resumeWaiter(true) }
                return busy
            }
        )
        let scene = SceneModel()

        let task = Task {
            defer { resumeWaiter(false) }
            return await thumbs.render(scene: scene)
        }
        let sawMultiplePolls = await withCheckedContinuation { continuation in
            if yieldChecks >= 2 {
                continuation.resume(returning: true)
            } else {
                secondYieldContinuation = continuation
                if yieldChecks >= 1 { startPollTimeoutIfNeeded() }
            }
        }
        #expect(sawMultiplePolls, "timed out or exited before ThumbnailRenderer polled shouldYield twice")
        #expect(yieldChecks >= 2, "ThumbnailRenderer should keep polling shouldYield while busy")
        #expect(thumbs.cachedCount == 0, "Thumbnail must stay yielded while viewport is busy")

        busy = false
        let image = try #require(await task.value)
        #expect(image.width == ThumbnailRenderer.defaultSize.x)
        #expect(thumbs.cachedCount == 1)
    }

    /// Average (R − B) across non-background pixels (0…255 scale; positive = warm, negative = cool).
    private static func shapeRedMinusBlue(_ image: PixelImage) -> Double {
        var diffSum = 0.0
        var count = 0
        for pixel in 0..<(image.width * image.height) {
            let b = Double(image.bytes[pixel * 4])
            let g = Double(image.bytes[pixel * 4 + 1])
            let r = Double(image.bytes[pixel * 4 + 2])
            if r + g + b > 18 {
                diffSum += r - b
                count += 1
            }
        }
        return diffSum / Double(max(count, 1))
    }

    @Test func cancelledRequestReturnsNilWithoutBlockingQueue() async throws {
        var busy = true
        let thumbs = ThumbnailRenderer(renderer: ReferenceImageTests.renderer, shouldYield: { busy })

        // Start a task that blocks on `shouldYield`, then cancel it.
        let firstTask = Task { await thumbs.render(scene: SceneModel()) }
        await Task.yield()
        firstTask.cancel()
        let firstResult = await firstTask.value
        #expect(firstResult == nil)

        // Once the viewport is idle again, a new request completes normally.
        busy = false
        var nextScene = SceneModel()
        nextScene.fractal.scale = 2.1
        let second = try #require(await thumbs.render(scene: nextScene))
        #expect(second.width == ThumbnailRenderer.defaultSize.x)
    }

    @Test func concurrentRequestsSerializeAndCancelCleanly() async throws {
        var busy = true
        let thumbs = ThumbnailRenderer(renderer: ReferenceImageTests.renderer, shouldYield: { busy })

        var sceneA = SceneModel(); sceneA.camera.yaw = 10
        var sceneB = SceneModel(); sceneB.camera.yaw = 20
        var sceneC = SceneModel(); sceneC.camera.yaw = 30

        let taskA = Task { await thumbs.render(scene: sceneA) }
        let taskB = Task { await thumbs.render(scene: sceneB) }
        let taskC = Task { await thumbs.render(scene: sceneC) }
        await Task.yield()

        // Cancel the middle queued waiter while A is paused on `shouldYield`.
        taskB.cancel()
        busy = false

        let resultA = await taskA.value
        let resultB = await taskB.value
        let resultC = await taskC.value
        #expect(resultA != nil)
        #expect(resultB == nil)
        #expect(resultC != nil)
    }

    @Test func draftRequestsPreemptQueuedRefinements() async throws {
        var busy = true
        let thumbs = ThumbnailRenderer(renderer: ReferenceImageTests.renderer, shouldYield: { busy })

        var sceneA = SceneModel(); sceneA.camera.yaw = 12
        var sceneB = SceneModel(); sceneB.camera.yaw = 24
        var sceneC = SceneModel(); sceneC.camera.yaw = 36

        var completionOrder: [String] = []
        // A acquires the slot and pauses on `shouldYield`.
        let taskA = Task {
            let image = await thumbs.render(scene: sceneA, samples: ThumbnailRenderer.draftSamples, priority: .draft)
            if image != nil { completionOrder.append("A") }
            return image
        }
        await Task.yield()

        // Queue a refined request (B) first, then a draft request (C) behind it.
        let taskB = Task {
            let image = await thumbs.render(scene: sceneB, samples: ThumbnailRenderer.defaultSamples, priority: .refined)
            if image != nil { completionOrder.append("B") }
            return image
        }
        await Task.yield()

        let taskC = Task {
            let image = await thumbs.render(scene: sceneC, samples: ThumbnailRenderer.draftSamples, priority: .draft)
            if image != nil { completionOrder.append("C") }
            return image
        }
        await Task.yield()
        #expect(thumbs.queuedCount == 2)

        busy = false
        let resultA = await taskA.value
        let resultB = await taskB.value
        let resultC = await taskC.value
        #expect(resultA != nil)
        #expect(resultB != nil)
        #expect(resultC != nil)
        #expect(completionOrder == ["A", "C", "B"],
                "Queued .draft request should run ahead of earlier .refined request, got \(completionOrder)")
    }

    @Test func refinedRenderEvictsSupersededDraftFromCache() async throws {
        let thumbs = ThumbnailRenderer(renderer: ReferenceImageTests.renderer)
        let scene = SceneModel()

        let draft = try #require(await thumbs.render(
            scene: scene, samples: ThumbnailRenderer.draftSamples, priority: .draft
        ))
        #expect(draft.width == ThumbnailRenderer.defaultSize.x)
        #expect(thumbs.cached(scene: scene, samples: ThumbnailRenderer.draftSamples) != nil)
        #expect(thumbs.cached(scene: scene, samples: ThumbnailRenderer.defaultSamples) == nil)
        #expect(thumbs.cachedCount == 1)

        // Refining the same scene replaces its 4-sample draft in the LRU cache.
        let refined = try #require(await thumbs.render(
            scene: scene, samples: ThumbnailRenderer.defaultSamples, priority: .refined
        ))
        #expect(refined.width == ThumbnailRenderer.defaultSize.x)
        #expect(thumbs.cached(scene: scene, samples: ThumbnailRenderer.defaultSamples) != nil)
        #expect(thumbs.cached(scene: scene, samples: ThumbnailRenderer.draftSamples) == nil)
        #expect(thumbs.cachedCount == 1)

        // A late lower-sample draft does not evict or crowd out an already-cached refined render.
        let lateDraft = try #require(await thumbs.render(
            scene: scene, samples: ThumbnailRenderer.draftSamples, priority: .draft
        ))
        #expect(lateDraft.width == ThumbnailRenderer.defaultSize.x)
        #expect(thumbs.cached(scene: scene, samples: ThumbnailRenderer.defaultSamples) != nil)
        #expect(thumbs.cached(scene: scene, samples: ThumbnailRenderer.draftSamples) == nil)
        #expect(thumbs.cachedCount == 1)
    }

    /// Review item 9: debounced live-scene thumbnails keep showing their previous image while
    /// waiting for a new uncached render, whereas immediate tiles (`debounce == .zero`, such as
    /// Variations rerolls) clear stale images right away.
    @Test func debouncedThumbnailKeepsPreviousImageUntilReplacementArrives() async throws {
        let provider = try #require(CGDataProvider(data: Data(repeating: 255, count: 16) as CFData))
        let placeholder = try #require(
            CGImage(
                width: 2, height: 2, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 8,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil, shouldInterpolate: false, intent: .defaultIntent
            )
        )
        var scene = SceneModel()
        scene.fractal.scale = 2.1

        // Debounced slot: must not push `nil` before rendering draft/refined replacements.
        var debouncedUpdates: [Bool] = []
        await SceneThumbnail.loadImage(
            scene: scene,
            size: SIMD2(2, 2),
            samples: ThumbnailRenderer.defaultSamples,
            debounce: .milliseconds(10),
            cachedThumbnail: { _, _, _ in nil },
            renderThumbnail: { _, _, _, _ in placeholder }
        ) { debouncedUpdates.append($0 != nil) }
        #expect(debouncedUpdates == [true, true], "debounced slot cleared image to nil: \(debouncedUpdates)")

        // Immediate slot: clears stale image to nil first, then populates draft and refined.
        var immediateUpdates: [Bool] = []
        await SceneThumbnail.loadImage(
            scene: scene,
            size: SIMD2(2, 2),
            samples: ThumbnailRenderer.defaultSamples,
            debounce: .zero,
            cachedThumbnail: { _, _, _ in nil },
            renderThumbnail: { _, _, _, _ in placeholder }
        ) { immediateUpdates.append($0 != nil) }
        #expect(immediateUpdates == [false, true, true])
    }

    /// Review item 10: drawing a preset as a thumbnail caches only its single kernel without
    /// warming unused iteration counts, and subsequently drawing it in the viewport warms its
    /// sibling iteration family in the background even though its exact kernel was already cached.
    @Test func viewportDrawAfterThumbnailWarmsSiblingIterationPipelines() async throws {
        let renderer = Renderer()
        let thumbs = ThumbnailRenderer(renderer: renderer)
        let preset = try SceneModel.builtInPreset("Fossil Reliquary")
        try #require(PipelineKey(for: preset.fractal).hasOptions)

        // Thumbnail pre-caches only the preset's exact iteration count, leaving sibling builds off.
        let thumb = await thumbs.render(scene: preset, size: SIMD2(32, 24), samples: 1, priority: .draft)
        try #require(thumb != nil)
        #expect(renderer.hasCachedPipeline(for: preset.fractal))
        #expect(renderer.hasStartedSiblings(for: preset.fractal) == false)

        // Loading the preset into the viewport encodes a sample with default `warmSiblings: true`.
        _ = renderer.renderOffscreen(width: 16, height: 16, samples: 1, scene: preset, debugView: .normals)

        #expect(renderer.hasStartedSiblings(for: preset.fractal))
        await renderer.waitForBackgroundPipelines()

        var neighbor = preset.fractal
        neighbor.iterations = preset.fractal.iterations - 1
        #expect(renderer.hasCachedPipeline(for: neighbor))
    }
}
