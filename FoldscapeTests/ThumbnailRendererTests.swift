import CoreGraphics
import Testing
@testable import Foldscape

/// Background thumbnail rendering (`ThumbnailRenderer`): produces small non-blank images, caches
/// repeated requests, cancels queued callers cleanly, and yields while the viewport is busy.
@MainActor
struct ThumbnailRendererTests {
    @Test func rendersDefaultThumbnailAndCachesIt() async throws {
        let thumbs = ThumbnailRenderer(renderer: ReferenceImageTests.renderer)
        let scene = SceneModel()
        let first = try #require(await thumbs.render(scene: scene))
        #expect(first.width == ThumbnailRenderer.defaultSize.x)
        #expect(first.height == ThumbnailRenderer.defaultSize.y)
        #expect(thumbs.cachedCount == 1)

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
}
