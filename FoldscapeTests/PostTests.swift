import Foundation
import Metal
import Testing
@testable import Foldscape

/// The post stack: it changes only the present pass, so one accumulation can be shown with
/// any settings, again and again. The tests start from `plain` (step 9's ACES at ×1.1, which
/// suits the reference scene's pale colours), not from the default.
@Suite(.tags(.gpu))
@MainActor
struct PostTests {
    static let renderer = ReferenceImageTests.renderer
    static let width = 80, height = 60
    static let plain = Post(exposure: Post.referenceExposure, toneMap: .aces)
    /// One small accumulation of the reference scene, shared by every test.
    static let accumulation = renderer.renderAccumulation(width: width, height: height, samples: 16,
                                                          scene: ReferenceImageTests.scene, debugView: .shaded)

    /// The shared accumulation through `post`, as 8-bit sRGB pixels.
    /// `focusRatio`: where the focus plane is, as the window and a final render pass the lens's.
    static func present(_ post: Post, debugView: DebugView = .shaded, focusRatio: Float = 1) throws -> PixelImage {
        let output = try #require(renderer.device.makeTexture2D(Renderer.pixelFormat, width: width, height: height,
            usage: .shaderWrite, storageMode: .shared))
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        renderer.encodePresent(from: accumulation, sampleCount: 16, into: output, on: commandBuffer,
                               debugView: debugView, post: post, focusRatio: focusRatio)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        return PixelImage(texture: output)
    }

    static func meanBrightness(_ image: PixelImage) -> Double {
        var total = 0
        for (index, byte) in image.bytes.enumerated() where index % 4 != 3 { total += Int(byte) }
        return Double(total) / Double(image.width * image.height * 3)
    }

    /// Showing other settings and coming back gives the same picture: the samples aren't touched.
    @Test func presentingAgainLeavesTheSamplesAlone() throws {
        let first = try Self.present(Self.plain)
        var other = Self.plain
        other.toneMap = .filmic
        other.exposure = 3
        _ = try Self.present(other)
        #expect(try Self.present(Self.plain).bytes == first.bytes)
    }

    @Test func exposureBrightensAndDarkens() throws {
        var post = Self.plain
        let normal = Self.meanBrightness(try Self.present(post))
        post.exposure += 1
        let brighter = Self.meanBrightness(try Self.present(post))
        post.exposure -= 2
        let darker = Self.meanBrightness(try Self.present(post))
        #expect(darker < normal && normal < brighter)
    }

    /// Every curve gives a plausible picture (not black, not white), different from ACES.
    @Test(arguments: Post.ToneMap.allCases)
    func everyToneCurveGivesAPicture(_ toneMap: Post.ToneMap) throws {
        var post = Self.plain
        post.toneMap = toneMap
        let image = try Self.present(post)
        let brightness = Self.meanBrightness(image)
        #expect(brightness > 40 && brightness < 220, "\(toneMap): mean \(brightness)")
        if toneMap != .aces {
            #expect(image.bytes != (try Self.present(Self.plain)).bytes)
        }
    }

    /// Grain comes from the pixel's position only: the same picture every time.
    @Test func grainRepeats() throws {
        var post = Self.plain
        post.grain = 0.05
        let first = try Self.present(post)
        #expect(first.bytes != (try Self.present(Self.plain)).bytes)
        #expect(try Self.present(post).bytes == first.bytes)
        let offscreen = { Self.renderer.renderOffscreen(width: 40, height: 30, samples: 2, scene: Self.grainy, debugView: .shaded) }
        #expect(PixelImage(texture: offscreen()).bytes == PixelImage(texture: offscreen()).bytes)
    }
    static let grainy: SceneModel = {
        var scene = ReferenceImageTests.scene
        scene.post.grain = 0.1
        return scene
    }()

    /// The vignette darkens the corners and leaves the middle alone.
    @Test func vignetteDarkensTheCorners() throws {
        var post = Self.plain
        post.vignette = 1
        let plain = try Self.present(Self.plain), vignetted = try Self.present(post)
        func pixel(_ image: PixelImage, _ x: Int, _ y: Int) -> Int {
            let i = (y * image.width + x) * 4
            return Int(image.bytes[i]) + Int(image.bytes[i + 1]) + Int(image.bytes[i + 2])
        }
        #expect(pixel(vignetted, 0, 0) < pixel(plain, 0, 0))
        #expect(abs(pixel(vignetted, Self.width / 2, Self.height / 2) - pixel(plain, Self.width / 2, Self.height / 2)) <= 3)
    }

    /// Chromatic aberration moves red and blue but not green, and nothing at the centre.
    @Test func chromaticAberrationShiftsRedAndBlueOnly() throws {
        var post = Self.plain
        post.chromaticAberration = 0.03
        let plain = try Self.present(Self.plain), shifted = try Self.present(post)
        var greenDiffers = 0, redOrBlueDiffers = 0
        for index in stride(from: 0, to: plain.bytes.count, by: 4) {  // B, G, R, A
            if abs(Int(plain.bytes[index + 1]) - Int(shifted.bytes[index + 1])) > 1 { greenDiffers += 1 }
            if plain.bytes[index] != shifted.bytes[index] || plain.bytes[index + 2] != shifted.bytes[index + 2] {
                redOrBlueDiffers += 1
            }
        }
        #expect(greenDiffers == 0)
        #expect(redOrBlueDiffers > plain.bytes.count / 4 / 10)
    }

    /// Lift raises the shadows, gamma above 1 brightens the midtones, gain scales; a gain on
    /// one channel changes only that channel.
    @Test func gradeMovesTheRightThings() throws {
        let plain = Self.meanBrightness(try Self.present(Self.plain))
        for change in [{ (g: inout Grade) in g.all.lift = 0.1 }, { $0.all.gamma = 1.5 }, { $0.all.gain = 1.2 }] {
            var post = Self.plain
            change(&post.grade)
            #expect(Self.meanBrightness(try Self.present(post)) > plain + 2)
        }
        var post = Self.plain
        post.grade.blue.gain = 0.8
        let before = try Self.present(Self.plain), after = try Self.present(post)
        var changed: [Int] = [0, 0, 0, 0], darker: [Int] = [0, 0, 0, 0]
        for index in before.bytes.indices where before.bytes[index] != after.bytes[index] {
            changed[index % 4] += 1
            if after.bytes[index] < before.bytes[index] { darker[index % 4] += 1 }
        }
        // B, G, R, A
        #expect(changed[1] == 0 && changed[2] == 0, "changed per channel (B, G, R, A): \(changed)")
        #expect(darker[0] > before.bytes.count / 4 / 2, "darker per channel: \(darker)")
    }

    @Test func gradeCombinesAllWithEachChannel() {
        let grade = Grade(all: .init(lift: 0.1, gamma: 2, gain: 0.5), red: .init(lift: 0.05, gamma: 1.5, gain: 2))
        func close(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool { ((a - b) * (a - b)).sum() < 1e-20 }
        #expect(close(grade.lift, [0.15, 0.1, 0.1]))
        #expect(close(grade.gamma, [3, 2, 2]))
        #expect(close(grade.gain, [1, 0.5, 0.5]))
    }

    /// The shared accumulation as the window gets it: 16-bit float, linear, values past 1 allowed.
    static func presentForWindow(_ post: Post, headroom: Float) throws -> [Float] {
        let output = try #require(renderer.device.makeTexture2D(Renderer.windowPixelFormat, width: width, height: height,
            usage: .shaderWrite, storageMode: .shared))
        let commandBuffer = try #require(renderer.commandQueue.makeCommandBuffer())
        renderer.encodePresent(from: accumulation, sampleCount: 16, into: output, on: commandBuffer,
                               debugView: .shaded, post: post, headroom: headroom)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        var halves = [Float16](repeating: 0, count: width * height * 4)
        output.getBytes(&halves, bytesPerRow: width * 8, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return halves.map(Float.init)
    }

    /// HDR stretches only the brightest part: anything at or below half white is untouched,
    /// nothing passes the headroom, and some highlights go past white. Headroom 1 is the
    /// ordinary picture, never past white.
    @Test func hdrStretchesOnlyTheHighlights() throws {
        var post = Self.plain
        post.exposure = 1.5  // so the small test image has highlights
        let ordinary = try Self.presentForWindow(post, headroom: 1)
        let hdr = try Self.presentForWindow(post, headroom: 4)
        #expect(ordinary.allSatisfy { $0 <= 1 })
        let hdrBrightest = try #require(hdr.max())
        #expect(hdrBrightest > 1.5 && hdrBrightest <= 4.01)
        for pixel in stride(from: 0, to: ordinary.count, by: 4) {
            let brightest = try #require(ordinary[pixel..<pixel + 3].max())
            if brightest <= 0.5 {
                #expect(hdr[pixel..<pixel + 3] == ordinary[pixel..<pixel + 3])
                if hdr[pixel..<pixel + 3] != ordinary[pixel..<pixel + 3] { return }  // one failure is enough
            }
        }
    }

    /// Debug colours are shown exactly as they are.
    @Test func debugViewsIgnorePost() throws {
        var post = Self.plain
        post.exposure = 4
        post.toneMap = .filmic
        post.bloom = 0.8
        post.vignette = 1
        post.grain = 0.1
        post.chromaticAberration = 0.03
        post.depthAberration = 0.03
        post.lensDistortion = 0.25
        post.grade.all.gain = 2
        post.curve.all.midtones = 0.75
        #expect(try Self.present(post, debugView: .normals).bytes == Self.present(Self.plain, debugView: .normals).bytes)
    }

    /// Optical bloom adds bright-highlight halo energy without darkening the picture, and a higher
    /// threshold isolates fewer highlights.
    @Test func opticalBloomBrightensHighlightsAndRespectsThreshold() throws {
        var lowThresh = Self.plain
        lowThresh.bloom = 0.8
        lowThresh.bloomThreshold = 0.2
        lowThresh.bloomRadius = 0.6

        var highThresh = lowThresh
        highThresh.bloomThreshold = 3.0

        let base = try Self.present(Self.plain)
        let bloomed = try Self.present(lowThresh)
        let isolated = try Self.present(highThresh)

        #expect(Self.meanBrightness(bloomed) > Self.meanBrightness(base) + 2)
        #expect(Self.meanBrightness(bloomed) > Self.meanBrightness(isolated))
        #expect(Self.meanBrightness(isolated) >= Self.meanBrightness(base) - 0.5)
    }

    /// Depth-coupled chromatic aberration shifts red/blue while keeping green anchored.
    @Test func depthAberrationShiftsRedAndBlueOnly() throws {
        var post = Self.plain
        post.depthAberration = 0.03
        let plain = try Self.present(Self.plain), shifted = try Self.present(post)
        var greenDiffers = 0, redOrBlueDiffers = 0
        for index in stride(from: 0, to: plain.bytes.count, by: 4) {
            if abs(Int(plain.bytes[index + 1]) - Int(shifted.bytes[index + 1])) > 1 { greenDiffers += 1 }
            if plain.bytes[index] != shifted.bytes[index] || plain.bytes[index + 2] != shifted.bytes[index + 2] {
                redOrBlueDiffers += 1
            }
        }
        #expect(greenDiffers == 0)
        #expect(redOrBlueDiffers > plain.bytes.count / 4 / 10)

        // Coupled to depth: the shift grows with a pixel's distance from the focus plane, so
        // moving the plane changes the picture. (An aberration that ignored depth passed
        // before: outside review T2 #17.)
        let focusedNear = try Self.present(post, focusRatio: 0.25)
        var movedWithTheFocus = 0
        for index in stride(from: 0, to: shifted.bytes.count, by: 4)
        where shifted.bytes[index] != focusedNear.bytes[index] || shifted.bytes[index + 2] != focusedNear.bytes[index + 2] {
            movedWithTheFocus += 1
        }
        #expect(movedWithTheFocus > plain.bytes.count / 4 / 10, "the shift doesn't follow the focus plane")
    }

    /// Barrel and pincushion lens distortion bend the image without leaving black border pixels.
    @Test(arguments: [0.3, -0.3])
    func lensDistortionWarpsWithoutBlackBorders(amount: Double) throws {
        var post = Self.plain
        post.lensDistortion = amount
        let plain = try Self.present(Self.plain), warped = try Self.present(post)
        #expect(warped.bytes != plain.bytes)
        // Corner pixel in the lit reference scene stays non-black (auto edge-fit scaling).
        let cornerSum = Int(warped.bytes[0]) + Int(warped.bytes[1]) + Int(warped.bytes[2])
        #expect(cornerSum > 30)
    }

    /// The 5-point monotone cubic spline is identity at defaults, monotone for rising points,
    /// and shapes luminance and individual RGB channels in Present.metal.
    @Test func toneCurveSplineShapesLuminanceAndChannels() throws {
        let identity = ToneCurveSpline.Channel()
        for step in 0...10 {
            let x = Double(step) / 10.0
            #expect(abs(identity.evaluate(x) - x) < 1e-12)
        }
        let sCurve = ToneCurveSpline.Channel(blacks: 0.0, shadows: 0.15, midtones: 0.5, highlights: 0.85, whites: 1.0)
        var prev = -1.0
        for step in 0...40 {
            let y = sCurve.evaluate(Double(step) / 40.0)
            #expect(y >= prev - 1e-12 && y >= 0 && y <= 1)
            prev = y
        }

        let plain = try Self.present(Self.plain)
        var lifted = Self.plain
        lifted.curve.all.midtones = 0.72
        #expect(Self.meanBrightness(try Self.present(lifted)) > Self.meanBrightness(plain) + 5)

        var redDrop = Self.plain
        redDrop.curve.red.midtones = 0.25
        redDrop.curve.red.highlights = 0.55
        let after = try Self.present(redDrop)
        var changed: [Int] = [0, 0, 0, 0], darker: [Int] = [0, 0, 0, 0]
        for index in plain.bytes.indices where plain.bytes[index] != after.bytes[index] {
            changed[index % 4] += 1
            if after.bytes[index] < plain.bytes[index] { darker[index % 4] += 1 }
        }
        // B, G, R, A
        #expect(changed[0] == 0 && changed[1] == 0, "only red should change: \(changed)")
        #expect(darker[2] > plain.bytes.count / 4 / 2)
    }
}
