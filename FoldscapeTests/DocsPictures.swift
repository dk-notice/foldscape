import Foundation
import Testing
@testable import Foldscape

/// The pictures in the README and `docs/` (step 27c): the default scene and every built-in preset,
/// rendered the way a final render is (raw path tracing, no denoiser), and the default scene in each
/// debug view (27c-2; not Motion, which is gray while nothing moves). Not a pass/fail test, and off
/// unless asked for; `scripts/docs-pictures.sh` runs it and copies the result into `docs/images/`.
///
///     TEST_RUNNER_DOCS_PICTURES=1 scripts/test.sh DocsPictures
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeDocsPictures/*.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["DOCS_PICTURES"] != nil))
struct DocsPictures {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeDocsPictures")
    static let width = 960, height = 600, samples = 512

    /// "Fractal Dodecahedron" → "fractal-dodecahedron", so file names need no quoting in Markdown.
    static func fileName(_ name: String) -> String {
        name.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: "-")
    }

    @Test func presetPictures() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        var scenes = [(name: "default", scene: SceneModel())]
        scenes += PresetLibrary.standard.builtInPresets().map { ("preset-" + Self.fileName($0.name), $0.scene) }
        #expect(scenes.count > 1)
        for (name, scene) in scenes {
            let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                width: Self.width, height: Self.height, samples: Self.samples, scene: scene, debugView: .shaded))
            try picture.writePNG(to: Self.output.appending(path: name + ".png"))
        }
        print("DOCS PICTURES: \(Self.output.path)")
    }

    /// Half size: they sit three to a row in `docs/how-it-works.md`. A few samples smooth the edges;
    /// the views themselves have no noise.
    @Test func debugViewPictures() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let views: [DebugView] = [.normals, .steps, .depth, .distance, .albedo]
        for view in views {
            let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                width: Self.width / 2, height: Self.height / 2, samples: 16, scene: SceneModel(), debugView: view))
            try picture.writePNG(to: Self.output.appending(path: "debug-" + Self.fileName(view.name) + ".png"))
        }
    }
}
