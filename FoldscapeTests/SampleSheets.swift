import CoreGraphics
import CoreText
import Foundation
import ImageIO
import Metal
import Testing
import UniformTypeIdentifiers
@testable import Foldscape

/// Step 15's samples test, kept for re-checking the sample numbers later. Step 31a added the
/// shiny scenes (`shinySheets`) and the speckles round a shape's foot on a half-shiny ground
/// (`speckles`). Not a pass/fail test: it renders comparison sheets and clips for the owner to
/// look at. Off unless asked for, because it takes many minutes:
///
///     TEST_RUNNER_SAMPLE_SHEETS=1 scripts/test.sh SampleSheets
///     TEST_RUNNER_SAMPLE_SHEETS=1 scripts/test.sh SampleSheets/shinySheets SampleSheets/speckles
///
/// `TEST_RUNNER_SAMPLE_SCENES="Gold,Mirror"` keeps only the scenes whose name contains one of
/// those (not for `speckles`), and writes its table as `chosen-numbers….md`, beside the full one.
///
/// Output goes to `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeSamples` (tests can't write to
/// ~/Documents). Results and decisions: `docs/features/rendering.md`.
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
    /// Step 15's numbers were measured on the old default (the reference box, Planes); since step 17b
    /// "Default" is the Fractal Dodecahedron with a gradient, so compare new runs with each other.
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

    /// Step 31a's scenes: each shine beside its matte twin, so a run says how many times the
    /// samples a shine costs. Top half: the fractal's own shine, in the default view. Bottom
    /// half: the default shape on a ground, seen as `GroundSheets.shineSheets` sees it, the crop
    /// at the shape's foot where the ground reflects it.
    static func shinyScenes() -> [(name: String, scene: SceneModel, crop: SIMD2<Double>)] {
        let presets = PresetLibrary.standard.builtInPresets()
        guard let megastructure = presets.first(where: { $0.name == "Megastructure" })?.scene
        else { fatalError("No preset Megastructure") }
        func shiny(_ scene: SceneModel, roughness: Double, metal: Double) -> SceneModel {
            var scene = scene
            scene.material.roughness = roughness
            scene.material.metal = metal
            return scene
        }
        let goldColour = MaterialSheets.plain([1.0, 0.77, 0.34], in: SceneModel())
        let steelColour = MaterialSheets.plain([0.77, 0.78, 0.78], in: megastructure)

        var onGround = GroundSheets.scenes()[0].scene
        onGround.camera.pitch = 14
        let lowest = GroundSheets.footprint(of: onGround).lowest
        func ground(_ ground: Ground) -> SceneModel {
            var scene = onGround
            scene.ground = ground
            scene.ground.height = lowest
            return scene
        }
        var water = Ground(isShown: true, colour: [0.01, 0.03, 0.04], roughness: 0.05, metal: 0)
        water.ripples = 0.1
        let centre: SIMD2<Double> = [0.5, 0.5], foot = Self.footCrop
        return [
            ("Matte", SceneModel(), centre),
            ("Satin", shiny(SceneModel(), roughness: 0.5, metal: 0), centre),
            ("Polished", shiny(SceneModel(), roughness: 0.15, metal: 0), centre),
            ("Gold colour, matte", goldColour, centre),
            ("Gold", shiny(goldColour, roughness: 0.3, metal: 1), centre),
            ("Megastructure steel colour, matte", steelColour, centre),
            ("Megastructure steel", shiny(steelColour, roughness: 0.3, metal: 1), centre),
            ("Matte ground", ground(Ground(isShown: true)), foot),
            ("Mirror ground", ground(Ground(isShown: true, colour: [0.8, 0.8, 0.8], roughness: 0, metal: 1)), foot),
            ("Rippled water", ground(water), foot),
            (Self.speckleScene, ground(Ground(isShown: true, colour: [0.8, 0.8, 0.8], roughness: 0.2, metal: 1)), foot),
        ]
    }

    /// Where the shape stands on the ground in `shinyScenes()`' ground views.
    static let footCrop: SIMD2<Double> = [0.48, 0.76]
    /// The ground that showed bright speckles round the shape's foot before step 31b
    /// (`docs/features/surface.md`, Decisions); `speckles` measures that they stay away.
    static let speckleScene = "Brushed metal ground"

    /// Only the scenes named in `SAMPLE_SCENES`, if it is set.
    static func chosen(_ scenes: [(name: String, scene: SceneModel, crop: SIMD2<Double>)])
        -> [(name: String, scene: SceneModel, crop: SIMD2<Double>)] {
        guard let wanted = ProcessInfo.processInfo.environment["SAMPLE_SCENES"] else { return scenes }
        let parts = wanted.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        return scenes.filter { scene in parts.contains { scene.name.lowercased().contains($0) } }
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
        try Self.run(Self.scenes(), numbers: "numbers.md")
    }

    /// Step 31a: the same sheets for surfaces and grounds with a shine.
    @Test func shinySheets() throws {
        try Self.run(Self.shinyScenes(), numbers: "numbers-shiny.md")
    }

    /// Step 31a: how long speckles round the shape's foot last, if there are any. Far more
    /// samples than the other sheets, and a longer reference: a speckle is one very bright
    /// sample in a pixel, so a 4096-sample render may still hold some.
    @Test func speckles() throws {
        guard var scene = Self.shinyScenes().first(where: { $0.name == Self.speckleScene }) else { return }
        scene.name = "Speckles"
        try Self.run([scene], counts: [64, 256, 1024, 4096], referenceSamples: 16384, numbers: "numbers-speckles.md",
                     allScenes: true)
    }

    static func run(_ scenes: [(name: String, scene: SceneModel, crop: SIMD2<Double>)], counts: [Int] = counts,
                    referenceSamples: Int = referenceSamples, numbers: String, allScenes: Bool = false) throws {
        let isChosen = !allScenes && ProcessInfo.processInfo.environment["SAMPLE_SCENES"] != nil
        var table = "| Scene | Samples | Raw | Window | Denoised |\n|---|---|---|---|---|\n"
        for (name, scene, crop) in isChosen ? Self.chosen(scenes) : scenes {
            let started = Date()
            let reference = PixelImage(texture: Self.renderer.renderOffscreen(
                width: Self.width, height: Self.height, samples: referenceSamples, scene: scene, debugView: .shaded))
            let referenceSeconds = Date().timeIntervalSince(started)
            let rows = Self.progressive(scene: scene, reference: reference, counts: counts)
            for (samples, tiles) in rows {
                let cells = Version.allCases.map { version in
                    let c = tiles[version]!.comparison
                    return String(format: "%.2f (%.1f %%)", c.meanDifference, c.noticeableShare * 100)
                }
                table += "| \(name) | \(samples) | " + cells.joined(separator: " | ") + " |\n"
            }
            try Self.sheet(name: name, reference: reference, referenceSamples: referenceSamples, rows: rows, crop: crop)
                .writePNG(to: Self.output.appending(path: "sheet-\(name).png"))
            try reference.writePNG(to: Self.output.appending(path: "reference-\(name).png"))
            table += "| \(name) | (\(referenceSamples)-sample reference took \(Int(referenceSeconds)) s) | | | |\n"
        }
        table = "Mean difference from the \(referenceSamples)-sample reference, 8-bit steps "
            + "(share of pixels off by more than 8). \(Self.width)×\(Self.height).\n\n" + table
        try table.write(to: Self.output.appending(path: isChosen ? "chosen-" + numbers : numbers), atomically: true, encoding: .utf8)
        print(table)
    }

    /// One run to the largest count, as the window refines: one sample at a time, the still
    /// denoiser fed the running sum after each (its memory builds up as in the window). At each
    /// count, the three versions are presented and compared with the reference.
    static func progressive(scene: SceneModel, reference: PixelImage, counts: [Int] = counts) -> [(Int, [Version: Tile])] {
        guard let denoiser = Denoiser(device: renderer.device, inputWidth: width, inputHeight: height, outputWidth: width, outputHeight: height)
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
    static func sheet(name: String, reference: PixelImage, referenceSamples: Int = referenceSamples,
                      rows: [(Int, [Version: Tile])], crop: SIMD2<Double>) -> PixelImage {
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
}
