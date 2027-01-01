import CoreGraphics
import Foundation
import ImageIO
import Metal
import Testing
@testable import Foldscape

/// The final render: tiles don't change the picture, it matches the offscreen (window)
/// picture, stop and cancel behave, and every file format keeps what it promises.
@Suite(.tags(.gpu))
@MainActor
struct FinalRenderTests {
    static let renderer = PostTests.renderer
    static let scene = ReferenceImageTests.scene
    let folder = FileManager.default.temporaryDirectory.appending(path: "FoldscapeFinalRenderTests-\(UUID().uuidString)")

    /// A GPU-only texture's contents, as floats (RGBA per pixel).
    static func floats(_ texture: MTLTexture) throws -> [Float] {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: texture.pixelFormat, width: texture.width, height: texture.height, mipmapped: false)
        descriptor.storageMode = .shared
        let copy = try #require(renderer.device.makeTexture(descriptor: descriptor))
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        let blit = try #require(commandBuffer.makeBlitCommandEncoder())
        blit.copy(from: texture, to: copy)
        blit.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        return copy.rgbaFloats()
    }

    func file(_ name: String) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: name)
    }

    /// Small tiles with ragged edges give exactly the samples of one whole-image pass.
    @Test func tilesDontChangeThePicture() async throws {
        let render = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 100, height: 70, samples: 5, tileSide: 32)
        try await render.run()
        let whole = Self.renderer.renderAccumulation(width: 100, height: 70, samples: 5, scene: Self.scene, debugView: .shaded)
        #expect(try Self.floats(try #require(render.accumulation)) == whole.rgbaFloats())
        #expect(render.samplesDone == 5)
    }

    /// A PNG final render is exactly the offscreen picture: the window's look.
    @Test func pngMatchesTheOffscreenPicture() async throws {
        var scene = Self.scene
        scene.post.grain = 0.05
        scene.post.vignette = 1
        let render = FinalRender(renderer: Self.renderer, scene: scene, width: 80, height: 60, samples: 4, tileSide: 48)
        try await render.run()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = try file("match.png")
        try await render.save(as: .png, to: url)
        let offscreen = PixelImage(texture: Self.renderer.renderOffscreen(width: 80, height: 60, samples: 4,
                                                                           scene: scene, debugView: .shaded))
        #expect(PixelImage(contentsOf: url)?.bytes == offscreen.bytes)
        #expect(try SceneFile.scene(fromImageAt: url) == scene)
    }

    /// Stop finishes the sample under way and keeps it (at least one).
    @Test func stopKeepsWholeSamples() async throws {
        // Big enough to take several GPU jobs (each about 4 million pixel-samples at first).
        let render = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 512, height: 512, samples: 50, tileSide: 200)
        var asked = 0
        try await render.run(shouldPause: {
            asked += 1
            if asked == 3 { render.stop() }
            return false
        })
        #expect(render.targetSamples >= 1 && render.targetSamples < 50)
        #expect(render.samplesDone == render.targetSamples)
        #expect(render.accumulation != nil)
    }

    /// Pausing waits; cancelling (even while paused) throws and keeps nothing.
    @Test func cancelWhilePausedThrows() async {
        let render = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 32, height: 32, samples: 4)
        let task = Task { try await render.run(shouldPause: { true }) }
        while !render.isPaused { await Task.yield() }
        #expect(render.isPaused && render.samplesDone == 0)
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(render.accumulation == nil)
    }

    /// Bug fix (2026-12-24): Stop pressed while the render waits for the window to be still acts
    /// at once, instead of when the pause ends. It still keeps one whole sample.
    @Test func stopWhilePausedEndsTheRender() async throws {
        let render = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 32, height: 32, samples: 4)
        // No clock: the test counts how often the render asks whether to pause. (It used to give
        // the render 10 s, and failed in full runs whenever other tests held the main thread
        // that long.) The window stops "following the mouse" by itself after 200 askings, so a
        // Stop that doesn't end the wait fails the count below instead of hanging the run.
        var asked = 0
        let task = Task { try await render.run(shouldPause: { asked += 1; return asked < 200 }) }
        while !render.isPaused { await Task.yield() }
        render.stop()
        let askedAtStop = asked
        try await task.value
        #expect(asked <= askedAtStop + 1, "the render went on waiting after Stop: it asked \(asked - askedAtStop) more times")
        #expect(render.samplesDone == 1 && render.targetSamples == 1)
        #expect(!render.isPaused)
    }

    /// Saving before `run()` completes must throw an explicit error rather than returning silently.
    @Test func saveBeforeRunThrowsNotRendered() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let render = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 32, height: 32, samples: 1)
        let url = try file("never-rendered.png")
        await #expect(throws: FinalRender.RenderError.self) {
            try await render.save(as: .png, to: url)
        }
    }

    /// Starting a new final render drops a kept `unsavedFinalRender` only once the user agreed to
    /// lose it, and retrying a save ignores overlapping calls while one save is already running.
    @Test func startFinalRenderDropsAnUnsavedRenderOnlyWhenConfirmedAndRetryGuardsOverlap() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let state = AppState.forTests()
        let prior = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 32, height: 32, samples: 1)
        state.unsavedFinalRender = prior
        state.isSavingFinalRender = true
        #expect(state.isRendering)
        state.retrySaveFinalRender(prior, to: try file("ignored-overlap.png"))
        #expect(state.retrySaveTask == nil)
        state.startFinalRender(to: try file("blocked-while-saving.png"))
        #expect(state.finalRender == nil)
        state.isSavingFinalRender = false

        state.makeFinalRender = { scene, size, samples, offset, adaptive in
            FinalRender(renderer: Self.renderer, scene: scene, width: size.x, height: size.y,
                        samples: samples, randomOffset: offset, adaptiveSampling: adaptive)
        }
        state.finalRenderSettings.size = .custom
        state.finalRenderSettings.customWidth = 32
        state.finalRenderSettings.customHeight = 32
        state.finalRenderSettings.samples = 1
        state.startFinalRender(to: try file("confirmed.png"), discardingUnsaved: true)
        #expect(state.finalRender != nil)
        #expect(state.unsavedFinalRender == nil)
        await state.finalRenderTask?.value
    }

    /// Quit during a save retried from the strip (the outside review's T2 #10): the kept render
    /// was still "unsaved" until its file was written, so Quit showed the "couldn't be written"
    /// alert and could end mid-write. Quit now waits for `retriedSaveOutcome`: true once the
    /// file is there, false when the retry failed too and the render is still kept.
    @Test func aRetriedSaveUnderWayTellsQuitHowItEnded() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let state = AppState.forTests()
        #expect(state.retriedSaveOutcome == nil, "nothing to wait for")

        // A render that never ran can't be written: the retry fails.
        let unrun = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 32, height: 32, samples: 1)
        state.unsavedFinalRender = unrun
        state.retrySaveFinalRender(unrun, to: try file("fails-again.png"))
        let failed = try #require(state.retriedSaveOutcome)
        #expect(await failed.value == false)
        #expect(state.unsavedFinalRender === unrun, "still kept for the strip")
        #expect(state.retriedSaveOutcome == nil)

        let render = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 32, height: 32, samples: 1)
        try await render.run()
        state.unsavedFinalRender = render
        let url = try file("saved-on-retry.png")
        state.retrySaveFinalRender(render, to: url)
        let saved = try #require(state.retriedSaveOutcome)
        #expect(await saved.value == true)
        #expect(state.unsavedFinalRender == nil)
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    /// Without the user's yes, a finished render that couldn't be written stays, with its strip,
    /// and no new render starts (owner, 2026-12-21: ask first).
    @Test func withoutConfirmationTheUnsavedRenderStaysAndNothingStarts() throws {
        let state = AppState.forTests()
        let kept = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 32, height: 32, samples: 1)
        state.unsavedFinalRender = kept
        state.finalRenderOutcome = .failed("couldn't save")
        state.makeFinalRender = { scene, size, samples, offset, adaptive in
            Issue.record("made a new render")
            return FinalRender(renderer: Self.renderer, scene: scene, width: size.x, height: size.y,
                               samples: samples, randomOffset: offset, adaptiveSampling: adaptive)
        }
        state.startFinalRender(to: folder.appending(path: "never.png"))
        #expect(state.unsavedFinalRender === kept)
        #expect(state.finalRenderOutcome == .failed("couldn't save"))
        #expect(state.finalRender == nil && state.finalRenderTask == nil)
    }

    /// Every format writes a readable file; PNG 16-bit and the HDR file's ordinary picture
    /// look like the PNG; HDR has a gain map; EXR keeps light above white and a scene beside it.
    @Test func everyFormatWritesItsFile() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        var scene = Self.scene
        scene.post.exposure = 3  // so some light is well past white
        let render = FinalRender(renderer: Self.renderer, scene: scene, width: 80, height: 60, samples: 4)
        try await render.run()
        var urls: [FinalRenderSettings.Format: URL] = [:]
        for format in FinalRenderSettings.Format.allCases {
            let url = try file("formats.\(format.rawValue).\(format.contentType.preferredFilenameExtension!)")
            try? FileManager.default.removeItem(at: url)
            try await render.save(as: format, to: url)
            urls[format] = url
            if format.carriesScene { #expect(try SceneFile.scene(fromImageAt: url) == scene, "\(format)") }
        }
        let pngURL = try #require(urls[.png]), png16URL = try #require(urls[.png16])
        let hdrURL = try #require(urls[.hdr]), exrURL = try #require(urls[.exr])
        let png = try #require(PixelImage(contentsOf: pngURL))
        let png16 = try #require(PixelImage(contentsOf: png16URL))
        let heic = try #require(PixelImage(contentsOf: hdrURL))
        #expect(Self.largestDifference(png, png16) <= 1)
        // HEIC is lossy (colour is stored at half resolution), so sharp colour edges in this
        // tiny noisy picture shift by up to ~35 of 255; on average it's the same picture.
        let heicDifference = Self.meanDifference(png, heic)
        #expect(heicDifference < 2, "mean difference \(heicDifference)")

        let hdrSource = try #require(CGImageSourceCreateWithURL(hdrURL as CFURL, nil))
        #expect(CGImageSourceCopyAuxiliaryDataInfoAtIndex(hdrSource, 0, kCGImageAuxiliaryDataTypeISOGainMap) != nil)

        let exr = try #require(Self.largestValue(exrURL))
        #expect(exr > 1.5, "light past white is kept")
        let beside = FinalImage.sceneFileURL(besideImageAt: exrURL)
        #expect(try SceneFile.scene(from: Data(contentsOf: beside)) == scene)
    }

    /// `FinalImage.Picture.takeImage()` copies pixels to CPU and drops its GPU texture immediately
    /// so textures aren't held resident across ImageIO compression.
    @Test func finalImagePictureReleasesTextureAfterTakingImage() async throws {
        let render = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 32, height: 32, samples: 1)
        try await render.run()
        let pictures = try #require(await render.present(as: .png))
        #expect(pictures.count == 1)
        #expect(pictures[0].takeImage() != nil)
        #expect(pictures[0].takeImage() == nil)
    }

    /// Adaptive export sampling stops converged sky and flat blocks early while matching a full
    /// uniform render closely across the whole image, and saves cleanly through `FinalImage`.
    @Test func adaptiveSamplingSkipsConvergedBlocksAndMatchesFullRender() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let scene = SceneModel()
        let uniform = FinalRender(renderer: Self.renderer, scene: scene, width: 160, height: 100,
                                  samples: 128, tileSide: 64, adaptiveSampling: false)
        let adaptive = FinalRender(renderer: Self.renderer, scene: scene, width: 160, height: 100,
                                   samples: 128, tileSide: 64, adaptiveSampling: true)
        try await uniform.run()
        try await adaptive.run()
        #expect(adaptive.averageSamplesPerPixel < 80,
                "expected converged blocks to stop well below 128, got \(adaptive.averageSamplesPerPixel)")

        let uniformURL = try file("uniform.png")
        let adaptiveURL = try file("adaptive.png")
        try await uniform.save(as: .png, to: uniformURL)
        try await adaptive.save(as: .png, to: adaptiveURL)
        let uniformImg = try #require(PixelImage(contentsOf: uniformURL))
        let adaptiveImg = try #require(PixelImage(contentsOf: adaptiveURL))
        let meanDiff = Self.meanDifference(uniformImg, adaptiveImg)
        #expect(meanDiff < 1.5, "expected adaptive PNG to closely match uniform 128s, mean diff \(meanDiff)")
    }

    /// Stopping an adaptive render after at least one convergence evaluation normalizes mixed
    /// frozen-and-active blocks accurately and closely matches a uniform render at the stop count.
    @Test func adaptiveSamplingStopAndMinimumFallbackWorkCleanly() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        // At or below adaptiveMinSamples (16), adaptive falls back to the exact uniform path.
        let uni16 = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 64, height: 48,
                                samples: 16, tileSide: 32, adaptiveSampling: false)
        let ad16 = FinalRender(renderer: Self.renderer, scene: Self.scene, width: 64, height: 48,
                               samples: 16, tileSide: 32, adaptiveSampling: true)
        try await uni16.run()
        try await ad16.run()
        #expect(try Self.floats(try #require(ad16.accumulation)) == Self.floats(try #require(uni16.accumulation)))

        // Mid-render Stop & Save after >= 16 samples exercises mixed frozen + active normalization.
        let scene = SceneModel()
        let stopped = FinalRender(renderer: Self.renderer, scene: scene, width: 160, height: 100,
                                  samples: 128, tileSide: 64, adaptiveSampling: true)
        try await stopped.run(shouldPause: {
            if stopped.samplesDone >= FinalRender.adaptiveMinSamples { stopped.stop() }
            return false
        })
        #expect(stopped.targetSamples >= FinalRender.adaptiveMinSamples && stopped.targetSamples < 128)
        #expect(stopped.samplesDone == stopped.targetSamples)
        #expect(stopped.activeBlockFraction < 1.0, "expected at least one convergence pass before stopping")

        let stoppedURL = try file("adaptive-stopped.png")
        try await stopped.save(as: .png, to: stoppedURL)
        let ref = FinalRender(renderer: Self.renderer, scene: scene, width: 160, height: 100,
                              samples: stopped.targetSamples, tileSide: 64, adaptiveSampling: false)
        try await ref.run()
        let refURL = try file("adaptive-stopped-ref.png")
        try await ref.save(as: .png, to: refURL)
        let stoppedImg = try #require(PixelImage(contentsOf: stoppedURL))
        let refImg = try #require(PixelImage(contentsOf: refURL))
        let diff = Self.meanDifference(stoppedImg, refImg)
        #expect(diff < 1.5, "expected stopped adaptive PNG to match uniform \(stopped.targetSamples)s, mean diff \(diff)")
    }

    /// Tiles don't show in an adaptive render either: ragged tiles that cut through the 8-pixel
    /// blocks freeze the same blocks at the same sample as one tile over the whole picture.
    @Test func tilesDontChangeAnAdaptivePicture() async throws {
        let scene = SceneModel()
        func render(tileSide: Int) async throws -> FinalRender {
            let render = FinalRender(renderer: Self.renderer, scene: scene, width: 156, height: 100, samples: 80,
                                     tileSide: tileSide, adaptiveSampling: true)
            try await render.run()
            return render
        }
        let tiled = try await render(tileSide: 36), whole = try await render(tileSide: 512)
        #expect(whole.averageSamplesPerPixel > 16 && whole.averageSamplesPerPixel < 80,
                "the check needs blocks that froze at different samples, got \(whole.averageSamplesPerPixel)")
        #expect(tiled.averageSamplesPerPixel == whole.averageSamplesPerPixel)
        let a = try Self.floats(try #require(tiled.accumulation)), b = try Self.floats(try #require(whole.accumulation))
        let differing = zip(a, b).count { $0 != $1 }
        #expect(differing == 0, "\(differing) of \(a.count) values differ")
    }

    static func largestDifference(_ a: PixelImage, _ b: PixelImage) -> Int {
        zip(a.bytes, b.bytes).enumerated().reduce(0) { largest, pair in
            pair.offset % 4 == 3 ? largest : max(largest, abs(Int(pair.element.0) - Int(pair.element.1)))
        }
    }

    /// The average difference per colour channel, 0…255.
    static func meanDifference(_ a: PixelImage, _ b: PixelImage) -> Double {
        let total = zip(a.bytes, b.bytes).enumerated().reduce(0) { sum, pair in
            pair.offset % 4 == 3 ? sum : sum + abs(Int(pair.element.0) - Int(pair.element.1))
        }
        return Double(total) / Double(a.width * a.height * 3)
    }

    /// The brightest channel value in an OpenEXR file, read as linear float.
    static func largestValue(_ url: URL) -> Float? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let space = CGColorSpace(name: CGColorSpace.extendedLinearSRGB) else { return nil }
        var values = [Float](repeating: 0, count: image.width * image.height * 4)
        let drawn = values.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 32,
                bytesPerRow: image.width * 16, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue
                    | CGBitmapInfo.byteOrder32Little.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        return drawn ? values.enumerated().filter { $0.offset % 4 != 3 }.map(\.element).max() : nil
    }
}

/// Grain is measured against the picture's height: one pixel up to `GrainReferenceHeight`
/// (the window's look from step 9, unchanged), larger grains above, equally strong.
@Suite(.tags(.gpu))
@MainActor
struct GrainSizeTests {
    static let renderer = PostTests.renderer
    static let width = 64

    /// Flat mid-grey light through the present pass with strong grain; the green channel of each pixel.
    static func grain(height: Int) throws -> [Int] {
        let accumulation = renderer.makeAccumulation(width: width, height: height, storageMode: .shared)
        let grey = [Float](repeating: 0.18, count: width * height * 4)
        accumulation.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: grey,
                             bytesPerRow: width * 16)
        let output = try #require(renderer.device.makeTexture2D(Renderer.pixelFormat, width: width, height: height,
            usage: .shaderWrite, storageMode: .shared))
        var post = Post()
        post.grain = 0.2
        post.toneMap = .aces
        post.exposure = 0
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        renderer.encodePresent(from: accumulation, sampleCount: 1, into: output, on: commandBuffer,
                               debugView: .shaded, post: post)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        let bytes = PixelImage(texture: output).bytes
        return stride(from: 1, to: bytes.count, by: 4).map { Int(bytes[$0]) }
    }

    static func spread(_ values: [Int]) -> Double {
        let mean = Double(values.reduce(0, +)) / Double(values.count)
        return (values.map { pow(Double($0) - mean, 2) }.reduce(0, +) / Double(values.count)).squareRoot()
    }

    /// How alike neighbouring pixels are, −1…1 (0 for independent grain).
    static func neighbourLikeness(_ values: [Int]) -> Double {
        let mean = Double(values.reduce(0, +)) / Double(values.count)
        var together = 0.0, alone = 0.0
        for index in 0..<(values.count - 1) where (index + 1) % width != 0 {
            together += (Double(values[index]) - mean) * (Double(values[index + 1]) - mean)
            alone += pow(Double(values[index]) - mean, 2)
        }
        return together / alone
    }

    /// Up to the reference height grain is per pixel, as in step 9: the top of a tall picture
    /// matches a short one exactly.
    @Test func perPixelUpToTheReferenceHeight() throws {
        let short = try Self.grain(height: 60)
        let tall = try Self.grain(height: Int(GrainReferenceHeight))
        #expect(Array(tall.prefix(short.count)) == short)
        #expect(abs(Self.neighbourLikeness(tall)) < 0.1)
    }

    /// Four times as tall: grains about four pixels wide, as strong as before.
    @Test func largerGrainsInATallerPicture() throws {
        let reference = try Self.grain(height: Int(GrainReferenceHeight))
        let tall = try Self.grain(height: 4 * Int(GrainReferenceHeight))
        #expect(Self.neighbourLikeness(tall) > 0.6)
        let ratio = Self.spread(tall) / Self.spread(reference)
        #expect(ratio > 0.85 && ratio < 1.15, "spread ratio \(ratio)")
    }
}

@Suite(.tags(.model))
nonisolated struct FinalRenderSettingsTests {
    /// Past the GPU's limit both sides shrink alike, so the picture keeps the window's shape.
    @Test func tooBigKeepsTheShape() {
        var settings = FinalRenderSettings()
        settings.size = .window(scale: 4)
        #expect(settings.pixelSize(window: SIMD2(5120, 2600)) == SIMD2(16384, 8320))
        #expect(settings.pixelSize(window: SIMD2(1000, 500)) == SIMD2(4000, 2000))
    }
}
