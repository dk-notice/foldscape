import Foundation
import Testing
@testable import Foldscape

/// Bug fix (after step 17a): the Gradient coloring must not depend on the render size. The same
/// scene rendered small and rendered four times as large (then shrunk) must show the same colours.
/// It didn't: the orbit was read a pixel's width off the surface, so a small render came out lilac
/// where the window showed green (`onSurface()`, docs/features/surface.md).
///
/// Compared in the albedo view (the surface colour alone, no lighting noise), averaged over 16
/// jittered samples a pixel, so the only differences left are the fine detail a larger render
/// resolves (a few edge pixels) and any colour shift.
@Suite(.tags(.gpu))
@MainActor
struct GradientSizeTests {
    static let small = (width: 240, height: 150)
    static let factor = 4
    static let samples = 16

    /// Fixed scenes, so a new default can't change them. The dodecahedron (scale 2.75) showed
    /// the bug most; the scale-2 reference fractal checks the shapes 13b was tuned on.
    /// `limit`: the largest allowed difference of the average shape colour (0–255). Measured before
    /// the fix 17.3 and 4.2, after it 4.7 and 0.6: the dodecahedron's finest detail only shows
    /// at the larger size. (At Repeat 2 the dodecahedron's colour was pixel-sized noise before
    /// the fix, the same mixture at both sizes, so that case couldn't tell the two apart.)
    @Test(arguments: [("Gradient coloring", 0.25, 8.0), ("scale-2 reference", 2.0, 2.0)])
    func coloursDontDependOnRenderSize(name: String, repeats: Double, limit: Double) throws {
        var scene = try Self.scene(name)
        scene.material.gradientCount = 5
        scene.material.gradientRepeat = repeats

        let renderer = ReferenceImageTests.renderer
        let small = PixelImage(texture: renderer.renderOffscreen(
            width: Self.small.width, height: Self.small.height, samples: Self.samples, scene: scene, debugView: .albedo))
        let large = PixelImage(texture: renderer.renderOffscreen(
            width: Self.small.width * Self.factor, height: Self.small.height * Self.factor,
            samples: Self.samples, scene: scene, debugView: .albedo))
        let shrunk = large.shrunk(by: Self.factor)
        let difference = averageShapeColourDifference(small, shrunk)

        let label = "gradient-size-\(name)-\(repeats)"
        // The pictures are kept only when the check fails, as the reference images' are; an
        // earlier failure's are cleared, so the folder shows current ones only.
        let smallURL = ReferenceImageTests.outputFolder.appending(path: "\(label)-small.png")
        let largeURL = ReferenceImageTests.outputFolder.appending(path: "\(label)-large.png")
        try? FileManager.default.removeItem(at: smallURL)
        try? FileManager.default.removeItem(at: largeURL)
        if difference >= limit {
            try small.writePNG(to: smallURL)
            try shrunk.writePNG(to: largeURL)
        }
        #expect(difference < limit, """
            \(name), Repeat \(repeats): the shape's average colour differs by \(difference) of 255 between \
            the small and large render (limit \(limit)). Both in \(ReferenceImageTests.outputFolder.path).
            """)
    }

    /// Object-space Curvature uses a fixed fractal-space probe step, so edge wear and crevice patina
    /// stay consistent across render sizes rather than shifting with pixel width.
    @Test func curvatureDoesntDependOnRenderSize() throws {
        var scene = Self.scaleTwoScene
        scene.material.gradientSource = .curvature
        scene.material.gradientClamp = true
        scene.material.gradientMin = 0.2
        scene.material.gradientMax = 0.8
        scene.material.gradientCount = 3

        let renderer = ReferenceImageTests.renderer
        let small = PixelImage(texture: renderer.renderOffscreen(
            width: Self.small.width, height: Self.small.height, samples: Self.samples, scene: scene, debugView: .albedo))
        let large = PixelImage(texture: renderer.renderOffscreen(
            width: Self.small.width * Self.factor, height: Self.small.height * Self.factor,
            samples: Self.samples, scene: scene, debugView: .albedo))
        let shrunk = large.shrunk(by: Self.factor)
        let difference = averageShapeColourDifference(small, shrunk)
        #expect(difference < 4.0, "Curvature average colour shifted by \(difference) of 255 across render sizes")
    }

    /// Bug fix (2026-12-31, outside review #4): Micro-bump tilts the normal the light sees, and
    /// must leave the gradient alone. It didn't: the point the gradient reads (`onSurface()`)
    /// was found by stepping along the tilted normal, which lands somewhere else on the
    /// surface, so the colours moved as the Amount went up.
    /// Compared in the albedo view with the Upward Tint off (that one reads the tilted normal on
    /// purpose). `moved` is the pixels, of 1000, that differ by more than 2 of 255: measured
    /// 135 (Orbit), 136 (Cavity) and 191 (Creases) before the fix, fewer than 2 after it.
    @Test(arguments: [Material.GradientSource.orbit, .cavity, .crease])
    func microBumpDoesntMoveTheGradient(source: Material.GradientSource) throws {
        var flat = try Self.scene("Gradient coloring")
        flat.material.gradientSource = source
        flat.material.gradientCount = 5
        flat.material.slopeAmount = 0
        var bumpy = flat
        bumpy.material.bump = Material.bumpRange.upperBound

        let renderer = ReferenceImageTests.renderer
        func picture(_ scene: SceneModel) -> PixelImage {
            PixelImage(texture: renderer.renderOffscreen(
                width: Self.small.width, height: Self.small.height, samples: Self.samples, scene: scene, debugView: .albedo))
        }
        let a = picture(flat), b = picture(bumpy)
        var differing = 0
        for pixel in 0..<(a.width * a.height) {
            let difference = (0..<3).map { abs(Int(a.bytes[pixel * 4 + $0]) - Int(b.bytes[pixel * 4 + $0])) }.max() ?? 0
            if difference > 2 { differing += 1 }
        }
        let moved = 1000 * differing / (a.width * a.height)
        #expect(moved < 2, "\(source): Micro-bump changed the colour of \(moved) pixels in 1000")
    }

    /// Fixed scale-2 Menger-style fractal framed close, independent of current defaults.
    static var scaleTwoScene: SceneModel {
        var scene = ReferenceImageTests.scene
        scene.camera.distance = 2.3
        return scene
    }

    static func scene(_ name: String) throws -> SceneModel {
        if name == "scale-2 reference" { return scaleTwoScene }
        let url = ReferenceImageTests.referenceFolder.appending(path: "\(name).foldscape")
        return try SceneFile.contents(from: Data(contentsOf: url)).scene
    }
}

/// How differently two renders of the same view colour the shape: the largest channel difference
/// between their average shape colours, 0–255. A colour shift moves it; finer detail at one size
/// barely does. Only pixels that aren't background in either image count, so the sky doesn't
/// dilute it. The sky runs from top to bottom, so each row is compared with its left-edge pixel.
nonisolated private func averageShapeColourDifference(_ a: PixelImage, _ b: PixelImage) -> Double {
    precondition(a.width == b.width && a.height == b.height)
    func isBackground(_ image: PixelImage, _ pixel: Int) -> Bool {
        let edge = (pixel / image.width) * image.width
        return (0..<3).allSatisfy { abs(Int(image.bytes[pixel * 4 + $0]) - Int(image.bytes[edge * 4 + $0])) <= 2 }
    }
    var sumA = [0, 0, 0], sumB = [0, 0, 0], count = 0
    for pixel in 0..<(a.width * a.height) where !isBackground(a, pixel) || !isBackground(b, pixel) {
        for channel in 0..<3 {
            sumA[channel] += Int(a.bytes[pixel * 4 + channel])
            sumB[channel] += Int(b.bytes[pixel * 4 + channel])
        }
        count += 1
    }
    return ((0..<3).map { abs(Double(sumA[$0] - sumB[$0])) }.max() ?? 0) / Double(max(count, 1))
}
