import Foundation
import Testing
@testable import Foldscape

/// Bug fix (after step 17a): the Gradient coloring must not depend on the render size. The same
/// scene rendered small and rendered four times as large (then shrunk) must show the same colours.
/// It didn't: the orbit was read a pixel's width off the surface, so a small render came out lilac
/// where the window showed green (`onSurface()`, docs/steps/13b-gradient.md, "Fix").
///
/// Compared in the albedo view (the surface colour alone, no lighting noise), averaged over 16
/// jittered samples a pixel, so the only differences left are the fine detail a larger render
/// resolves (a few edge pixels) and any colour shift.
@MainActor
struct GradientSizeTests {
    static let small = (width: 240, height: 150)
    static let factor = 4
    static let samples = 16

    /// Fixed scene files, so a new default can't change them. The dodecahedron (scale 2.75) showed
    /// the bug most; the v1.0 default (scale 2) checks the shapes 13b was tuned on.
    @Test(arguments: [("Gradient coloring", 0.25), ("Gradient coloring", 2.0), ("Old v1.0 default", 2.0)])
    func coloursDontDependOnRenderSize(file: String, repeats: Double) throws {
        var scene = try Self.scene(file)
        scene.material.gradientAmount = 1
        scene.material.gradientCount = 5
        scene.material.gradientRepeat = repeats

        let renderer = ReferenceImageTests.renderer
        let small = PixelImage(texture: renderer.renderOffscreen(
            width: Self.small.width, height: Self.small.height, samples: Self.samples, scene: scene, debugView: .albedo))
        let large = PixelImage(texture: renderer.renderOffscreen(
            width: Self.small.width * Self.factor, height: Self.small.height * Self.factor,
            samples: Self.samples, scene: scene, debugView: .albedo))
        let shrunk = large.shrunk(by: Self.factor)
        let difference = ShapeColourDifference(small, shrunk)

        let name = "gradient-size-\(file)-\(repeats)"
        try small.writePNG(to: ReferenceImageTests.outputFolder.appending(path: "\(name)-small.png"))
        try shrunk.writePNG(to: ReferenceImageTests.outputFolder.appending(path: "\(name)-large.png"))
        // Measured (average, per pixel): before the fix 6.1 and 14.4 (dodecahedron, Repeat 0.25),
        // 0.6 and 7.2 (Repeat 2: so fine it was noise at both sizes), 4.2 and 23.9 (v1.0 default);
        // after it at most 1.7 and 9.3, what finer detail at the larger size accounts for.
        #expect(difference.average < 3 && difference.perPixel < 12, """
            \(file), Repeat \(repeats): the shape's colours differ between the small and large render: \
            average colour by \(difference.average) of 255, pixels by \(difference.perPixel) on average. \
            Both in \(ReferenceImageTests.outputFolder.path).
            """)
    }

    static func scene(_ file: String) throws -> SceneModel {
        let url = ReferenceImageTests.referenceFolder.appending(path: "\(file).foldscape")
        return try SceneFile.contents(from: Data(contentsOf: url)).scene
    }
}

/// How differently two renders of the same view colour the shape. Only pixels that aren't the
/// background (the corner pixel's colour) in either image count, so the sky doesn't dilute it.
/// `average`: the largest channel difference between the two images' average shape colours: a
/// colour shift moves it, finer detail at one size barely does. `perPixel`: the mean of each
/// pixel's largest channel difference, which also catches bands moving around.
struct ShapeColourDifference {
    let average: Double
    let perPixel: Double

    init(_ a: PixelImage, _ b: PixelImage) {
        precondition(a.width == b.width && a.height == b.height)
        func isBackground(_ image: PixelImage, _ pixel: Int) -> Bool {
            (0..<3).allSatisfy { abs(Int(image.bytes[pixel * 4 + $0]) - Int(image.bytes[$0])) <= 2 }
        }
        var sumA = [0, 0, 0], sumB = [0, 0, 0], pixelTotal = 0, count = 0
        for pixel in 0..<(a.width * a.height) where !isBackground(a, pixel) || !isBackground(b, pixel) {
            var largest = 0
            for channel in 0..<3 {
                let x = Int(a.bytes[pixel * 4 + channel]), y = Int(b.bytes[pixel * 4 + channel])
                sumA[channel] += x
                sumB[channel] += y
                largest = max(largest, abs(x - y))
            }
            pixelTotal += largest
            count += 1
        }
        let n = Double(max(count, 1))
        average = (0..<3).map { abs(Double(sumA[$0] - sumB[$0])) / n }.max()!
        perPixel = Double(pixelTotal) / n
    }
}
