import Foundation
import Testing
@testable import Foldscape

/// Renders fixed scenes offscreen and compares them with approved PNGs in
/// `FoldscapeTests/ReferenceImages/`.
///
/// The tests never touch the source folder. It lives in ~/Documents, which macOS guards: each
/// build is signed afresh, so macOS would ask for folder access after every build. Instead they
/// read the copies Xcode puts in the test bundle, and write images to `outputFolder`, the
/// system's temporary folder (`FoldscapeReferenceImages` inside it).
///
/// A failure means "look at it", not "it's broken". The render and an amplified difference
/// image are saved to `outputFolder`. If the change is intended (a new look, or a macOS/Xcode
/// update shifting pixels), approve it: copy the render over the PNG in
/// `FoldscapeTests/ReferenceImages/` (renaming `-actual.png` to `.png`) and run again.
/// A reference that doesn't exist yet is rendered to `outputFolder` and the test fails once:
/// look at it, then copy it in.
///
/// - Normals depends only on the formula and the marcher, so it should change rarely.
/// - Shaded is the path tracer at 256 samples, and is expected to need re-approving when the look changes
///   (steps 5, 7 and 9).
@MainActor  // the renderer is main-actor, like the rest of the app
@Suite(.tags(.gpu))
struct ReferenceImageTests {
    /// Fixed values rather than the defaults, so changing a default doesn't break the test.
    /// The fractal is step 2's, which had these values fixed in the shader.
    static let scene = SceneModel(
        camera: OrbitCamera(target: [0, 0, 0], distance: 5, yaw: -126, pitch: 24, fieldOfView: 42),
        fractal: Fractal(iterations: 11, planes: FoldPlane.mengerStyle,
                         preTransform: FractalTransform(),
                         postTransform: FractalTransform(rotation: [0.12 * 180 / .pi, 0, 0.20 * 180 / .pi]),
                         scale: 2, centre: [1, 1.08, 0.94], shape: BaseShape(size: 1)),
        // The reference path tracer's light (kifs_pt_bufferA.glsl), as in step 5; its
        // sandstone with step 7's fold colours over it.
        lighting: Lighting(sunAzimuth: Lighting.referenceSunAzimuth, sunElevation: Lighting.referenceSunElevation,
                           sunSize: 2 * atan(0.04) * 180 / .pi, sunBrightness: 2.6, sunColour: [1, 0.82, 0.62],
                           skyBrightness: 0.55, skyHorizon: [0.78, 0.70, 0.62], skyZenith: [0.36, 0.46, 0.62],
                           bounces: 3),
        material: Material(dark: [0.55, 0.36, 0.26], light: [0.86, 0.75, 0.61], top: [0.92, 0.89, 0.83],
                           planeColours: [[0.70, 0.25, 0.14], [0.85, 0.60, 0.20], [0.35, 0.50, 0.25],
                                          [0.25, 0.38, 0.58], [0.90, 0.82, 0.62], [0.55, 0.18, 0.10],
                                          [0.55, 0.52, 0.30]],
                           foldAmount: 0.8, foldDetail: 0.1, slopeAmount: 0.45, slopeAngle: 60, gradientAmount: 0),
        // Step 9's ACES at ×1.1.
        post: Post(exposure: Post.referenceExposure, toneMap: .aces))
    static let width = 400
    static let height = 300

    /// Where Xcode copies `ReferenceImages/` when it builds the tests.
    static let referenceFolder = Bundle(for: BundleToken.self).resourceURL!
    static let outputFolder = FileManager.default.temporaryDirectory.appending(path: "FoldscapeReferenceImages")

    static let renderer = Renderer()

    /// Debug views are finished after one sample. The path-traced view gets a fixed 256:
    /// the random numbers depend only on pixel and sample number, so the noise left in the
    /// image is the same on every run and the comparison stays tight.
    @Test(arguments: [("kifs-normals", DebugView.normals, 1), ("kifs-shaded", DebugView.shaded, 256)])
    func matchesReference(name: String, view: DebugView, samples: Int) throws {
        let texture = Self.renderer.renderOffscreen(width: Self.width, height: Self.height, samples: samples,
                                                    scene: Self.scene, debugView: view)
        let actual = PixelImage(texture: texture)
        let referenceURL = Self.referenceFolder.appending(path: "\(name).png")

        let actualURL = Self.outputFolder.appending(path: "\(name)-actual.png")
        let differenceURL = Self.outputFolder.appending(path: "\(name)-difference.png")
        // Clear any images from an earlier failure, so the folder only shows current ones.
        try? FileManager.default.removeItem(at: actualURL)
        try? FileManager.default.removeItem(at: differenceURL)
        try FileManager.default.createDirectory(at: Self.outputFolder, withIntermediateDirectories: true)

        guard let expected = PixelImage(contentsOf: referenceURL) else {
            try actual.writePNG(to: actualURL)
            Issue.record("No reference for \(name) in the test bundle. Render saved as \(actualURL.path): look at it, then copy it to FoldscapeTests/ReferenceImages/\(name).png.")
            return
        }

        guard expected.width == actual.width && expected.height == actual.height else {
            try actual.writePNG(to: actualURL)
            Issue.record("\(name).png is \(expected.width)×\(expected.height), the render is \(actual.width)×\(actual.height). Render saved in \(Self.outputFolder.path).")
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
            Images saved in \(Self.outputFolder.path).
            """)
    }
}

/// Lets `Bundle(for:)` find the test bundle; Swift Testing's structs can't be used for that.
private final class BundleToken {}
