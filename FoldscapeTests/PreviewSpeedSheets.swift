import Foundation
import Metal
import MetalFX
import Testing
@testable import Foldscape

/// Step 18a's speed test: what each window speed-up candidate costs and how the moving preview
/// looks with it. Not pass/fail; off unless asked for (a few minutes), run alone:
///
///     TEST_RUNNER_SPEED_SHEETS=1 scripts/test.sh PreviewSpeedSheets
///
/// Output in `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeSpeed`: `numbers.md` and a sheet per
/// scene. On-screen frame rates come from `OrbitBenchmark` in the app instead (offscreen there
/// is no screen to pace against). Results: `docs/steps/18a-speed-measurements.md`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SPEED_SHEETS"] != nil))
struct PreviewSpeedSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeSpeed")
    /// The full window on a 16-inch MacBook Pro screen, as in the earlier timings (step 5, 6).
    static let width = 2304, height = 1800
    /// Preview frames per run: the denoiser settles in ~10, the rest are timed.
    static let frames = 40, warmUpFrames = 10
    /// 30° a second at 60 frames a second, a steady drag.
    static let degreesPerFrame = 0.5
    static let referenceSamples = 512
    static let cropWidth = 480, cropHeight = 300

    static func scenes() -> [(name: String, scene: SceneModel)] {
        let presets = PresetLibrary.standard.builtInPresets()
        func preset(_ name: String) -> SceneModel {
            guard let found = presets.first(where: { $0.name == name }) else { fatalError("No preset \(name)") }
            return found.scene
        }
        return [("Default", SceneModel()), ("Megastructure", preset("Megastructure")), ("Coral", preset("Coral"))]
    }

    struct Variant {
        var name: String
        var scale = 2
        var relaxation: Float = 1
        var bounces: Int?
        var groupWidth: Int?
    }

    static let variants: [Variant] = [
        Variant(name: "Today (½)"),
        Variant(name: "⅓ size", scale: 3),
        Variant(name: "Relaxed 1.2", relaxation: 1.2),
        Variant(name: "Relaxed 1.5", relaxation: 1.5),
        Variant(name: "1 bounce", bounces: 1),
        Variant(name: "2 bounces", bounces: 2),
        Variant(name: "8×4 groups", groupWidth: 8),
        Variant(name: "16×2 groups", groupWidth: 16),
    ]

    @Test func previewVariants() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        var table = "## Moving preview, \(Self.width)×\(Self.height), denoised (GPU ms per frame, median; error vs \(Self.referenceSamples) samples)\n\n"
        table += "| Scene | " + Self.variants.map(\.name).joined(separator: " | ") + " |\n"
        table += "|---|" + Self.variants.map { _ in "---|" }.joined() + "\n"
        for (name, scene) in Self.scenes() {
            var last = scene
            last.camera.yaw += Self.degreesPerFrame * Double(Self.frames - 1)
            let reference = PixelImage(texture: Self.renderer.renderOffscreen(
                width: Self.width, height: Self.height, samples: Self.referenceSamples, scene: last, debugView: .shaded))
            var cells: [String] = []
            var tiles: [(String, PixelImage, String)] = [("\(Self.referenceSamples) samples", reference, "reference")]
            for variant in Self.variants {
                let (milliseconds, image) = Self.preview(scene, variant)
                let comparison = ImageComparison(image, reference)
                let numbers = String(format: "%.1f ms · %.2f / %.1f %%", milliseconds, comparison.meanDifference,
                                     comparison.noticeableShare * 100)
                cells.append(numbers)
                tiles.append((variant.name, image, numbers))
            }
            table += "| \(name) | " + cells.joined(separator: " | ") + " |\n"
            try Self.sheet(name: name, tiles: tiles).writePNG(to: Self.output.appending(path: "preview-\(name).png"))
        }
        table += "\nError: mean difference in 8-bit steps / share of pixels off by more than 8.\n\n"
        table += try Self.refineTimings()
        table += try Self.metalFXCosts()
        try table.write(to: Self.output.appending(path: "numbers.md"), atomically: true, encoding: .utf8)
        print(table)
    }

    /// One orbiting preview run as the window draws it: each frame a fresh one-sample image at
    /// the preview size, denoised and enlarged by MetalFX, presented at full size.
    /// Returns the median GPU time per frame and the last frame.
    static func preview(_ scene: SceneModel, _ variant: Variant) -> (Double, PixelImage) {
        let inputWidth = width / variant.scale, inputHeight = height / variant.scale
        guard let denoiser = Denoiser(device: renderer.device, commandQueue: renderer.commandQueue,
                                      inputWidth: inputWidth, inputHeight: inputHeight,
                                      outputWidth: width, outputHeight: height)
        else { fatalError("No denoiser for \(variant.name)") }
        renderer.sampleGroupWidth = variant.groupWidth
        defer { renderer.sampleGroupWidth = nil }
        let accumulation = renderer.makeAccumulation(width: inputWidth, height: inputHeight)
        let picture = offscreenTexture()
        var sampled = scene
        if let bounces = variant.bounces { sampled.lighting.bounces = min(sampled.lighting.bounces, bounces) }
        var previous: OrbitCamera?
        var times: [Double] = []
        for frame in 0..<frames {
            var moving = sampled
            moving.camera.yaw += degreesPerFrame * Double(frame)
            guard let commandBuffer = renderer.commandQueue.makeCommandBuffer() else { fatalError() }
            let jitter = Denoiser.jitter(frame: frame)
            renderer.encodeSample(into: accumulation, sampleIndex: 0, on: commandBuffer, scene: moving,
                                  debugView: .shaded, randomOffset: frame, jitter: jitter, guides: denoiser.guides,
                                  previousCamera: previous, marchRelaxation: variant.relaxation)
            denoiser.encode(colour: accumulation, sampleCount: 1, camera: moving.camera, jitter: jitter,
                            resetHistory: frame == 0, exposureScale: Float(moving.post.exposureScale), on: commandBuffer)
            renderer.encodePresent(from: accumulation, sampleCount: 1, into: picture, on: commandBuffer,
                                   debugView: .shaded, post: moving.post, denoised: denoiser.output)
            commandBuffer.commit()
            commandBuffer.waitUntilCompleted()
            if frame >= warmUpFrames { times.append((commandBuffer.gpuEndTime - commandBuffer.gpuStartTime) * 1000) }
            previous = moving.camera
        }
        return (median(times), PixelImage(texture: picture))
    }

    /// Full-size samples (refining, final renders): the thread-group shapes and relaxation,
    /// which would apply there too. Relaxation's picture is compared with plain marching at
    /// the same samples and random numbers, so any difference is the marcher's.
    static func refineTimings() throws -> String {
        var text = "## Full-size samples (refine, final renders): GPU ms per sample, median of 16\n\n"
        text += "| Scene | Today | 8×4 groups | 16×2 groups | Relaxed 1.2 | Relaxed 1.5 | Relaxed 1.5 vs plain, 64 samples |\n"
        text += "|---|---|---|---|---|---|---|\n"
        for (name, scene) in scenes() {
            func time(groupWidth: Int? = nil, relaxation: Float = 1) -> Double {
                renderer.sampleGroupWidth = groupWidth
                defer { renderer.sampleGroupWidth = nil }
                let accumulation = renderer.makeAccumulation(width: width, height: height)
                var times: [Double] = []
                for index in 0..<20 {
                    guard let commandBuffer = renderer.commandQueue.makeCommandBuffer() else { fatalError() }
                    renderer.encodeSample(into: accumulation, sampleIndex: index, on: commandBuffer, scene: scene,
                                          debugView: .shaded, marchRelaxation: relaxation)
                    commandBuffer.commit()
                    commandBuffer.waitUntilCompleted()
                    if index >= 4 { times.append((commandBuffer.gpuEndTime - commandBuffer.gpuStartTime) * 1000) }
                }
                return median(times)
            }
            let plain = render(scene, samples: 64, relaxation: 1)
            let relaxed = render(scene, samples: 64, relaxation: 1.5)
            let comparison = ImageComparison(relaxed, plain)
            try comparison.differenceImage.writePNG(to: output.appending(path: "relaxed-difference-\(name).png"))
            text += String(format: "| %@ | %.1f | %.1f | %.1f | %.1f | %.1f | %.2f / %.2f %% |\n", name, time(),
                           time(groupWidth: 8), time(groupWidth: 16), time(relaxation: 1.2), time(relaxation: 1.5),
                           comparison.meanDifference, comparison.noticeableShare * 100)
        }
        return text + "\n"
    }

    static func render(_ scene: SceneModel, samples: Int, relaxation: Float) -> PixelImage {
        let accumulation = renderer.makeAccumulation(width: width, height: height)
        let picture = offscreenTexture()
        guard let commandBuffer = renderer.commandQueue.makeCommandBuffer() else { fatalError() }
        for index in 0..<samples {
            renderer.encodeSample(into: accumulation, sampleIndex: index, on: commandBuffer, scene: scene,
                                  debugView: .shaded, marchRelaxation: relaxation)
        }
        renderer.encodePresent(from: accumulation, sampleCount: samples, into: picture, on: commandBuffer,
                               debugView: .shaded, post: scene.post)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        return PixelImage(texture: picture)
    }

    /// What two more MetalFX passes would add per frame. Only the cost: their textures hold
    /// nothing in particular, and the cost doesn't depend on the content.
    /// - Frame interpolation: one invented frame between two full-size frames.
    /// - Spatial scaler: the raw preview (Denoise off) enlarged to full size, ½ and ⅓.
    static func metalFXCosts() throws -> String {
        let device = renderer.device
        func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, _ usage: MTLTextureUsage) -> MTLTexture {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
            descriptor.usage = usage.union([.shaderRead, .shaderWrite])
            descriptor.storageMode = .private
            return device.makeTexture(descriptor: descriptor)!
        }
        func timed(_ encode: (MTLCommandBuffer) -> Void) -> Double {
            var times: [Double] = []
            for index in 0..<24 {
                let commandBuffer = renderer.commandQueue.makeCommandBuffer()!
                encode(commandBuffer)
                commandBuffer.commit()
                commandBuffer.waitUntilCompleted()
                if index >= 8 { times.append((commandBuffer.gpuEndTime - commandBuffer.gpuStartTime) * 1000) }
            }
            return median(times)
        }
        var text = "## MetalFX passes, GPU ms each\n\n"

        let interpolatorDescriptor = MTLFXFrameInterpolatorDescriptor()
        interpolatorDescriptor.colorTextureFormat = .rgba16Float
        interpolatorDescriptor.outputTextureFormat = .rgba16Float
        interpolatorDescriptor.depthTextureFormat = GuideImages.depthFormat
        interpolatorDescriptor.motionTextureFormat = GuideImages.motionFormat
        interpolatorDescriptor.inputWidth = width
        interpolatorDescriptor.inputHeight = height
        interpolatorDescriptor.outputWidth = width
        interpolatorDescriptor.outputHeight = height
        if MTLFXFrameInterpolatorDescriptor.supportsDevice(device),
           let interpolator = interpolatorDescriptor.makeFrameInterpolator(device: device) {
            let colour = texture(.rgba16Float, width, height, interpolator.colorTextureUsage)
            let previous = texture(.rgba16Float, width, height, interpolator.colorTextureUsage)
            let depth = texture(GuideImages.depthFormat, width, height, interpolator.depthTextureUsage)
            let motion = texture(GuideImages.motionFormat, width, height, interpolator.motionTextureUsage)
            let out = texture(.rgba16Float, width, height, interpolator.outputTextureUsage)
            let camera = OrbitCamera()
            let milliseconds = timed { commandBuffer in
                interpolator.colorTexture = colour
                interpolator.prevColorTexture = previous
                interpolator.depthTexture = depth
                interpolator.motionTexture = motion
                interpolator.outputTexture = out
                interpolator.motionVectorScaleX = 1
                interpolator.motionVectorScaleY = 1
                interpolator.deltaTime = 1 / 60
                interpolator.nearPlane = 0.01
                interpolator.farPlane = 100
                interpolator.fieldOfView = Float(camera.fieldOfView)
                interpolator.aspectRatio = Float(width) / Float(height)
                interpolator.isDepthReversed = true
                interpolator.encode(commandBuffer: commandBuffer)
            }
            text += String(format: "- Frame interpolation, %d×%d: %.2f ms per invented frame\n", width, height, milliseconds)
        } else {
            text += "- Frame interpolation: not available on this GPU\n"
        }

        for scale in [2, 3] {
            let descriptor = MTLFXSpatialScalerDescriptor()
            descriptor.colorTextureFormat = .rgba16Float
            descriptor.outputTextureFormat = .rgba16Float
            descriptor.inputWidth = width / scale
            descriptor.inputHeight = height / scale
            descriptor.outputWidth = width
            descriptor.outputHeight = height
            descriptor.colorProcessingMode = .hdr
            guard let scaler = descriptor.makeSpatialScaler(device: device) else {
                text += "- Spatial scaler 1/\(scale): not available\n"
                continue
            }
            let input = texture(.rgba16Float, width / scale, height / scale, scaler.colorTextureUsage)
            let out = texture(.rgba16Float, width, height, scaler.outputTextureUsage)
            let milliseconds = timed { commandBuffer in
                scaler.colorTexture = input
                scaler.outputTexture = out
                scaler.encode(commandBuffer: commandBuffer)
            }
            text += String(format: "- Spatial scaler 1/%d → %d×%d: %.2f ms\n", scale, width, height, milliseconds)
        }
        return text + "\n"
    }

    static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        return sorted.isEmpty ? 0 : sorted[sorted.count / 2]
    }

    static func offscreenTexture() -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: Renderer.pixelFormat, width: width, height: height, mipmapped: false)
        descriptor.usage = [.shaderWrite]
        descriptor.storageMode = .shared
        return renderer.device.makeTexture(descriptor: descriptor)!
    }

    /// Crops from the middle of each picture at one render pixel per sheet pixel, in a grid
    /// of three, each captioned with its name and numbers.
    static func sheet(name: String, tiles: [(String, PixelImage, String)]) -> PixelImage {
        let gap = 8, caption = 40, header = 34, columns = 3
        let rows = (tiles.count + columns - 1) / columns
        let canvas = Canvas(width: gap + columns * (cropWidth + gap), height: header + rows * (cropHeight + caption + gap))
        canvas.text("\(name): moving preview after \(frames) frames, crops at full size", x: gap, y: 6, size: 20)
        let origin = SIMD2((width - cropWidth) / 2, (height - cropHeight) / 2)
        for (index, (label, image, numbers)) in tiles.enumerated() {
            let x = gap + (index % columns) * (cropWidth + gap)
            let y = header + (index / columns) * (cropHeight + caption + gap)
            canvas.image(image.centreCrop(origin, cropWidth, cropHeight), x: x, y: y)
            canvas.text(label, x: x, y: y + cropHeight + 2, size: 15)
            canvas.text(numbers, x: x, y: y + cropHeight + 20, size: 13)
        }
        return canvas.pixelImage()
    }
}

private extension PixelImage {
    func centreCrop(_ origin: SIMD2<Int>, _ cropWidth: Int, _ cropHeight: Int) -> PixelImage {
        var out = [UInt8](repeating: 0, count: cropWidth * cropHeight * 4)
        for row in 0..<cropHeight {
            let source = ((origin.y + row) * width + origin.x) * 4
            out.replaceSubrange(row * cropWidth * 4..<(row + 1) * cropWidth * 4,
                                with: bytes[source..<source + cropWidth * 4])
        }
        return PixelImage(width: cropWidth, height: cropHeight, bytes: out)
    }
}
