import Foundation
import Metal
import Testing
@testable import Foldscape

/// The post stack: it changes only the present pass, so one accumulation can be shown with
/// any settings, again and again. The default look itself is checked by the Shaded reference
/// image (`ReferenceImageTests`).
@MainActor
struct PostTests {
    static let renderer = Renderer()
    static let width = 80, height = 60
    /// One small accumulation of the reference scene, shared by every test.
    static let accumulation = renderer.renderAccumulation(width: width, height: height, samples: 16,
                                                          scene: ReferenceImageTests.scene, debugView: .shaded)

    /// The shared accumulation through `post`, as 8-bit sRGB pixels.
    static func present(_ post: Post, debugView: DebugView = .shaded) -> PixelImage {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: Renderer.pixelFormat, width: width, height: height, mipmapped: false)
        descriptor.usage = [.shaderWrite]
        descriptor.storageMode = .shared
        let output = renderer.device.makeTexture(descriptor: descriptor)!
        let commandBuffer = renderer.commandQueue.makeCommandBuffer()!
        renderer.encodePresent(from: accumulation, sampleCount: 16, into: output, on: commandBuffer,
                               debugView: debugView, post: post)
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
    @Test func presentingAgainLeavesTheSamplesAlone() {
        let first = Self.present(Post())
        var other = Post()
        other.toneMap = .reinhard
        other.exposure = 3
        _ = Self.present(other)
        #expect(Self.present(Post()).bytes == first.bytes)
    }

    @Test func exposureBrightensAndDarkens() {
        var post = Post()
        let normal = Self.meanBrightness(Self.present(post))
        post.exposure += 1
        let brighter = Self.meanBrightness(Self.present(post))
        post.exposure -= 2
        let darker = Self.meanBrightness(Self.present(post))
        #expect(darker < normal && normal < brighter)
    }

    /// Every curve gives a plausible picture (not black, not white), different from ACES.
    @Test(arguments: Post.ToneMap.allCases)
    func everyToneCurveGivesAPicture(_ toneMap: Post.ToneMap) {
        var post = Post()
        post.toneMap = toneMap
        let image = Self.present(post)
        let brightness = Self.meanBrightness(image)
        #expect(brightness > 40 && brightness < 220, "\(toneMap): mean \(brightness)")
        if toneMap != .aces {
            #expect(image.bytes != Self.present(Post()).bytes)
        }
    }

    /// Debug colours are shown exactly as they are.
    @Test func debugViewsIgnorePost() {
        var post = Post()
        post.exposure = 4
        post.toneMap = .reinhard
        #expect(Self.present(post, debugView: .normals).bytes == Self.present(Post(), debugView: .normals).bytes)
    }
}
