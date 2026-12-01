import CoreGraphics
import CoreText
import Foundation
import ImageIO
import Metal
import Testing
import UniformTypeIdentifiers
@testable import Foldscape

/// Step 15's samples test, kept for re-checking the sample numbers later (step 27, shiny
/// materials). Not a pass/fail test: it renders comparison sheets and clips for the owner to
/// look at. Off unless asked for, because it takes several minutes:
///
///     TEST_RUNNER_SAMPLE_SHEETS=1 xcodebuild test … -only-testing:FoldscapeTests/SampleSheets
///
/// Output goes to `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeSamples` (tests can't write to
/// ~/Documents). Results and decisions: `docs/steps/15-samples.md`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SAMPLE_SHEETS"] != nil))
struct SampleSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeSamples")

    /// Render size: like the timing renders; noise per pixel doesn't depend on it.
    static let width = 1600, height = 1000
    /// Tiles are crops at one render pixel per sheet pixel, so shrinking doesn't hide grain.
    static let cropWidth = 400, cropHeight = 250
    static let counts = [4, 8, 12, 16, 32, 64, 128, 1024]
    static let referenceSamples = 4096

    /// The scenes: today's default, the hard ones (deep crevices, Megastructure), and a wide aperture.
    static func scenes() -> [(name: String, scene: SceneModel, crop: SIMD2<Double>)] {
        let presets = PresetLibrary.standard.builtInPresets()
        func preset(_ name: String) -> SceneModel {
            guard let found = presets.first(where: { $0.name == name }) else { fatalError("No preset \(name)") }
            return found.scene
        }
        var wide = SceneModel()
        wide.lens.aperture = 0.04
        // Crop centres as fractions of the picture: somewhere with fine detail and crevices.
        return [
            ("Default", SceneModel(), [0.5, 0.5]),
            ("Megastructure", preset("Megastructure"), [0.5, 0.5]),
            ("Coral", preset("Coral"), [0.5, 0.5]),
            ("Wide aperture", wide, [0.62, 0.42]),
        ]
    }

    /// The three versions of a picture at each sample count.
    enum Version: String, CaseIterable {
        /// The plain average: what final renders and movie frames are.
        case raw = "Raw (final, video)"
        /// What the window shows: the denoised image fading into the raw one by 128 samples.
        case window = "Window (fade)"
        /// The denoised image alone: a possible denoised final render.
        case denoised = "Denoised"

        @MainActor func weight(samples: Int) -> Float {
            switch self {
            case .raw: 0
            case .window: ViewportRenderer.denoisedWeight(samples: samples)
            case .denoised: 1
            }
        }
    }

    struct Tile {
        var image: PixelImage
        var comparison: ImageComparison
    }

    @Test func sheets() throws {
        var table = "| Scene | Samples | Raw | Window | Denoised |\n|---|---|---|---|---|\n"
        for (name, scene, crop) in Self.scenes() {
            let started = Date()
            let reference = PixelImage(texture: Self.renderer.renderOffscreen(
                width: Self.width, height: Self.height, samples: Self.referenceSamples, scene: scene, debugView: .shaded))
            let referenceSeconds = Date().timeIntervalSince(started)
            let rows = Self.progressive(scene: scene, reference: reference)
            for (samples, tiles) in rows {
                let cells = Version.allCases.map { version in
                    let c = tiles[version]!.comparison
                    return String(format: "%.2f (%.1f %%)", c.meanDifference, c.noticeableShare * 100)
                }
                table += "| \(name) | \(samples) | " + cells.joined(separator: " | ") + " |\n"
            }
            try Self.sheet(name: name, reference: reference, rows: rows, crop: crop)
                .writePNG(to: Self.output.appending(path: "sheet-\(name).png"))
            try reference.writePNG(to: Self.output.appending(path: "reference-\(name).png"))
            table += "| \(name) | (\(Self.referenceSamples)-sample reference took \(Int(referenceSeconds)) s) | | | |\n"
        }
        table = "Mean difference from the \(Self.referenceSamples)-sample reference, 8-bit steps "
            + "(share of pixels off by more than 8). \(Self.width)×\(Self.height).\n\n" + table
        try table.write(to: Self.output.appending(path: "numbers.md"), atomically: true, encoding: .utf8)
        print(table)
    }

    /// One run to the largest count, as the window refines: one sample at a time, the still
    /// denoiser fed the running sum after each (its memory builds up as in the window). At each
    /// count, the three versions are presented and compared with the reference.
    static func progressive(scene: SceneModel, reference: PixelImage) -> [(Int, [Version: Tile])] {
        guard let denoiser = Denoiser(device: renderer.device, commandQueue: renderer.commandQueue,
                                      inputWidth: width, inputHeight: height, outputWidth: width, outputHeight: height)
        else { fatalError("No denoiser on this GPU") }
        let accumulation = renderer.makeAccumulation(width: width, height: height)
        var rows: [(Int, [Version: Tile])] = []
        for index in 0..<counts.last! {
            guard let commandBuffer = renderer.commandQueue.makeCommandBuffer() else { fatalError() }
            let samples = index + 1
            // Guides once, from the first sample (pixel centres), as the window does.
            renderer.encodeSample(into: accumulation, sampleIndex: index, on: commandBuffer, scene: scene,
                                  debugView: .shaded, guides: index == 0 ? denoiser.guides : nil)
            denoiser.encode(colour: accumulation, sampleCount: samples, camera: scene.camera, jitter: SIMD2(0.5, 0.5),
                            resetHistory: index == 0, exposureScale: Float(scene.post.exposureScale), on: commandBuffer)
            guard counts.contains(samples) else {
                commandBuffer.commit()
                continue
            }
            var outputs: [Version: MTLTexture] = [:]
            for version in Version.allCases {
                let texture = offscreenTexture()
                renderer.encodePresent(from: accumulation, sampleCount: samples, into: texture, on: commandBuffer,
                                       debugView: .shaded, post: scene.post, denoised: denoiser.output,
                                       denoisedSampleCount: samples, denoisedWeight: version.weight(samples: samples))
                outputs[version] = texture
            }
            commandBuffer.commit()
            commandBuffer.waitUntilCompleted()
            var tiles: [Version: Tile] = [:]
            for (version, texture) in outputs {
                let image = PixelImage(texture: texture)
                tiles[version] = Tile(image: image, comparison: ImageComparison(image, reference))
            }
            rows.append((samples, tiles))
        }
        return rows
    }

    static func offscreenTexture(width: Int = width, height: Int = height) -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: Renderer.pixelFormat, width: width, height: height, mipmapped: false)
        descriptor.usage = [.shaderWrite]
        descriptor.storageMode = .shared
        return renderer.device.makeTexture(descriptor: descriptor)!
    }

    // MARK: - The sheet

    static let gap = 8, labelWidth = 110, captionHeight = 22, headerHeight = 34

    /// Rows of sample counts; columns of each version and its difference from the reference
    /// (8× amplified: black is no difference). Top: the reference's crop and the whole picture.
    static func sheet(name: String, reference: PixelImage, rows: [(Int, [Version: Tile])],
                      crop: SIMD2<Double>) -> PixelImage {
        let origin = SIMD2(Int(crop.x * Double(width)) - cropWidth / 2, Int(crop.y * Double(height)) - cropHeight / 2)
        let cell = SIMD2(cropWidth + gap, cropHeight + captionHeight + gap)
        let sheetWidth = labelWidth + 6 * cell.x
        let topHeight = headerHeight + cropHeight + captionHeight + gap
        let sheetHeight = topHeight + headerHeight + rows.count * cell.y
        let canvas = Canvas(width: sheetWidth, height: sheetHeight)

        canvas.text("\(name): \(width)×\(height), crops at full size, difference images 8× amplified",
                    x: gap, y: 6, size: 20)
        canvas.image(reference.cropped(origin, cropWidth, cropHeight), x: labelWidth, y: headerHeight)
        canvas.text("\(referenceSamples) samples (reference)", x: labelWidth, y: headerHeight + cropHeight + 2, size: 14)
        let thumbnail = reference.shrunk(by: width / cropWidth)
        canvas.image(thumbnail, x: labelWidth + cell.x, y: headerHeight)
        canvas.rectangle(x: labelWidth + cell.x + origin.x * cropWidth / width, y: headerHeight + origin.y * cropWidth / width,
                         width: cropWidth * cropWidth / width, height: cropHeight * cropWidth / width)
        canvas.text("Whole picture (box: the crop)", x: labelWidth + cell.x, y: headerHeight + thumbnail.height + 2, size: 14)

        for (column, version) in Version.allCases.enumerated() {
            canvas.text(version.rawValue, x: labelWidth + 2 * column * cell.x, y: topHeight + 6, size: 18)
            canvas.text("difference", x: labelWidth + (2 * column + 1) * cell.x, y: topHeight + 6, size: 18)
        }
        for (row, (samples, tiles)) in rows.enumerated() {
            let y = topHeight + headerHeight + row * cell.y
            canvas.text("\(samples)", x: gap, y: y + cropHeight / 2 - 14, size: 28)
            for (column, version) in Version.allCases.enumerated() {
                let tile = tiles[version]!
                let x = labelWidth + 2 * column * cell.x
                canvas.image(tile.image.cropped(origin, cropWidth, cropHeight), x: x, y: y)
                canvas.image(tile.comparison.differenceImage.cropped(origin, cropWidth, cropHeight), x: x + cell.x, y: y)
                let weight = version.weight(samples: samples)
                let mix = version == .window ? String(format: ", %.0f %% denoised", weight * 100) : ""
                canvas.text(String(format: "mean %.2f, %.1f %% over 8%@", tile.comparison.meanDifference,
                                   tile.comparison.noticeableShare * 100, mix),
                            x: x + cell.x, y: y + cropHeight + 2, size: 14)
            }
        }
        return canvas.pixelImage()
    }

    // MARK: - Clips

    /// Short clips with the noise changing per frame, as in a movie: the default scene and
    /// Megastructure orbiting, four sample counts side by side (each quarter its own render).
    @Test func clips() async throws {
        let quarterWidth = 960, quarterHeight = 540
        let counts = [8, 12, 16, 32]
        let frameRate = 60, frames = 180
        for (name, scene, _) in Self.scenes().prefix(2) {
            let folder = Self.output.appending(path: "clip-\(name) frames")
            try? FileManager.default.removeItem(at: folder)
            var urls: [URL] = []
            for frame in 0..<frames {
                var moving = scene
                moving.camera.yaw += 20 * Double(frame) / Double(frames)  // 20° in 3 s
                let canvas = Canvas(width: 2 * quarterWidth, height: 2 * quarterHeight)
                for (quarter, samples) in counts.enumerated() {
                    let image = Self.renderFrame(moving, width: quarterWidth, height: quarterHeight, samples: samples,
                                                 randomOffset: VideoRender.randomOffset(frame: frame))
                    let x = (quarter % 2) * quarterWidth, y = (quarter / 2) * quarterHeight
                    canvas.image(image, x: x, y: y)
                    canvas.text("\(samples) samples", x: x + 12, y: y + 10, size: 26, shadow: true)
                }
                let url = folder.appending(path: String(format: "frame-%04d.png", frame))
                try canvas.pixelImage().writePNG(to: url)
                urls.append(url)
            }
            try await MovieWriter.write(frames: urls, to: Self.output.appending(path: "clip-\(name).mp4"), codec: .h264,
                                        width: 2 * quarterWidth, height: 2 * quarterHeight, frameRate: frameRate)
            try? FileManager.default.removeItem(at: folder)
        }
    }

    /// One raw video frame, seeded as `VideoRender` seeds frame `n`.
    static func renderFrame(_ scene: SceneModel, width: Int, height: Int, samples: Int, randomOffset: Int) -> PixelImage {
        let accumulation = renderer.makeAccumulation(width: width, height: height)
        let output = offscreenTexture(width: width, height: height)
        guard let commandBuffer = renderer.commandQueue.makeCommandBuffer() else { fatalError() }
        for index in 0..<samples {
            renderer.encodeSample(into: accumulation, sampleIndex: index, on: commandBuffer, scene: scene,
                                  debugView: .shaded, randomOffset: randomOffset)
        }
        renderer.encodePresent(from: accumulation, sampleCount: samples, into: output, on: commandBuffer,
                               debugView: .shaded, post: scene.post)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        return PixelImage(texture: output)
    }
}

// MARK: - Drawing helpers

private extension PixelImage {
    func cropped(_ origin: SIMD2<Int>, _ cropWidth: Int, _ cropHeight: Int) -> PixelImage {
        let x0 = min(max(origin.x, 0), width - cropWidth), y0 = min(max(origin.y, 0), height - cropHeight)
        var out = [UInt8](repeating: 0, count: cropWidth * cropHeight * 4)
        for row in 0..<cropHeight {
            let source = ((y0 + row) * width + x0) * 4
            out.replaceSubrange(row * cropWidth * 4..<(row + 1) * cropWidth * 4,
                                with: bytes[source..<source + cropWidth * 4])
        }
        return PixelImage(width: cropWidth, height: cropHeight, bytes: out)
    }

    /// Box-filtered down by a whole factor.
    func shrunk(by factor: Int) -> PixelImage {
        let w = width / factor, h = height / factor
        var out = [UInt8](repeating: 255, count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                for channel in 0..<3 {
                    var sum = 0
                    for dy in 0..<factor {
                        for dx in 0..<factor { sum += Int(bytes[((y * factor + dy) * width + x * factor + dx) * 4 + channel]) }
                    }
                    out[(y * w + x) * 4 + channel] = UInt8(sum / (factor * factor))
                }
            }
        }
        return PixelImage(width: w, height: h, bytes: out)
    }

    var cgImage: CGImage {
        var copy = bytes
        return copy.withUnsafeMutableBytes { buffer in
            CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)!
                .makeImage()!
        }
    }
}

/// A white sheet to paste images and text on, in top-down coordinates.
private final class Canvas {
    let width: Int, height: Int
    private let context: CGContext

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)!
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }

    func image(_ image: PixelImage, x: Int, y: Int) {
        context.draw(image.cgImage, in: CGRect(x: x, y: height - y - image.height, width: image.width, height: image.height))
    }

    func rectangle(x: Int, y: Int, width w: Int, height h: Int) {
        context.setStrokeColor(red: 1, green: 0.1, blue: 0.1, alpha: 1)
        context.setLineWidth(2)
        context.stroke(CGRect(x: x, y: height - y - h, width: w, height: h))
    }

    /// `y` is the top of the text.
    func text(_ string: String, x: Int, y: Int, size: CGFloat, shadow: Bool = false) {
        let font = CTFontCreateWithName("Helvetica" as CFString, size, nil)
        func draw(_ colour: CGColor, dx: CGFloat, dy: CGFloat) {
            let attributed = NSAttributedString(string: string, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): colour,
            ])
            let line = CTLineCreateWithAttributedString(attributed)
            context.textPosition = CGPoint(x: CGFloat(x) + dx, y: CGFloat(height - y) - size + dy)
            CTLineDraw(line, context)
        }
        if shadow { draw(CGColor(gray: 0, alpha: 0.8), dx: 2, dy: -2) }
        draw(shadow ? CGColor(gray: 1, alpha: 1) : CGColor(gray: 0, alpha: 1), dx: 0, dy: 0)
    }

    func pixelImage() -> PixelImage {
        let image = context.makeImage()!
        return PixelImage(image: image)!
    }
}
