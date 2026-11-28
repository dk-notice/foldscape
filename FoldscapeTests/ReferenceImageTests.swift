import Foundation
import Testing
@testable import Foldscape

/// Renders fixed scenes offscreen and compares them with approved PNGs in
/// `FoldscapeTests/ReferenceImages/`.
///
/// A failure means "look at it", not "it's broken". The rendered image and an amplified
/// difference image are saved to `build/ReferenceFailures/`. If the change is intended (a new
/// look, or a macOS/Xcode update shifting pixels), approve it by deleting the stored PNG and
/// running the tests again: a missing reference is recorded from the current render, and the
/// test fails once to say so.
///
/// - Normals depends only on the formula and the marcher, so it should change rarely.
/// - Shaded also covers lighting, and is expected to need re-approving when the look changes
///   (steps 5, 6 and 8).
@MainActor  // the renderer is main-actor, like the rest of the app
struct ReferenceImageTests {
    /// Fixed values rather than the defaults, so changing a default doesn't break the test.
    /// The fractal is step 2's, which had these values fixed in the shader.
    static let scene = SceneModel(
        camera: OrbitCamera(target: [0, 0, 0], distance: 5, yaw: -126, pitch: 24, fieldOfView: 42),
        fractal: Fractal(iterations: 11, scale: 2, centre: [1, 1.08, 0.94],
                         rotationAboutZ: 0.20 * 180 / .pi, rotationAboutX: 0.12 * 180 / .pi))
    static let width = 400
    static let height = 300

    /// FoldscapeTests/ in the source tree (found from this file's path), and the repo root above it.
    static let testsFolder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    static let referenceFolder = testsFolder.appending(path: "ReferenceImages")
    static let failureFolder = testsFolder.deletingLastPathComponent().appending(path: "build/ReferenceFailures")

    static let renderer = Renderer()

    @Test(arguments: [("kifs-normals", DebugView.normals), ("kifs-shaded", DebugView.shaded)])
    func matchesReference(name: String, view: DebugView) throws {
        let texture = Self.renderer.renderOffscreen(width: Self.width, height: Self.height,
                                                    scene: Self.scene, debugView: view)
        let actual = PixelImage(texture: texture)
        let referenceURL = Self.referenceFolder.appending(path: "\(name).png")

        guard let expected = PixelImage(contentsOf: referenceURL) else {
            try actual.writePNG(to: referenceURL)
            Issue.record("No reference for \(name): recorded one at \(referenceURL.path). Look at it, then run again.")
            return
        }
        let actualURL = Self.failureFolder.appending(path: "\(name)-actual.png")
        let differenceURL = Self.failureFolder.appending(path: "\(name)-difference.png")
        // Clear any images from an earlier failure, so the folder only shows current ones.
        try? FileManager.default.removeItem(at: actualURL)
        try? FileManager.default.removeItem(at: differenceURL)

        guard expected.width == actual.width && expected.height == actual.height else {
            try actual.writePNG(to: actualURL)
            Issue.record("\(name).png is \(expected.width)×\(expected.height), the render is \(actual.width)×\(actual.height). Render saved in \(Self.failureFolder.path).")
            return
        }

        let comparison = ImageComparison(actual, expected)
        if !comparison.isWithinTolerance {
            try actual.writePNG(to: actualURL)
            try comparison.differenceImage.writePNG(to: differenceURL)
        }
        #expect(comparison.isWithinTolerance, """
            \(name) differs from its reference: mean difference \(comparison.meanDifference) of 255, \
            \(comparison.noticeableShare * 100)% of pixels noticeably different. \
            Images saved in \(Self.failureFolder.path).
            """)
    }
}
