import Foundation
import Testing
@testable import Foldscape

/// Step 25b's glow sheet: glow sizes on the default scene (light and dark sky) and some presets,
/// to choose the defaults and check the largest size shows no circle at the bounding ball's edge.
/// Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_GLOW_SHEETS=1 scripts/test.sh GlowSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeGlow/glow-sizes.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["GLOW_SHEETS"] != nil))
struct GlowSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeGlow")
    static let tileWidth = 320, tileHeight = 213, samples = 64

    @Test func sizeSheet() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let presets = PresetLibrary.standard.builtInPresets()
        var dark = SceneModel()
        dark.lighting.skyBrightness = 0.05
        let names = ProcessInfo.processInfo.environment["GLOW_PRESETS"].map { $0.components(separatedBy: ",") }
            ?? ["Megastructure"]
        let extraScenes: [(String, SceneModel)] = try names.compactMap { name in
            if name == "Megastructure" { return (name, try SceneModel.megastructureFixture()) }
            return presets.first { $0.name == name }.map { (name, $0.scene) }
        }
        let scenes = [("Default", SceneModel()), ("Default, dark sky", dark)] + extraScenes
        let strength = Double(ProcessInfo.processInfo.environment["GLOW_STRENGTH"] ?? "") ?? Glow().strength
        let sizes = [0.003, 0.01, 0.02, Glow.sizeRange.upperBound]
        let labelHeight = 26, margin = 10
        let canvas = Canvas(width: margin + (sizes.count + 1) * (Self.tileWidth + margin),
                            height: labelHeight + scenes.count * (Self.tileHeight + labelHeight + margin))
        canvas.text("No glow", x: margin, y: 6, size: 16)
        for (c, size) in sizes.enumerated() {
            canvas.text("Size \(size * 100) %, strength \(strength)", x: margin + (c + 1) * (Self.tileWidth + margin), y: 6, size: 16)
        }
        for (r, (name, scene)) in scenes.enumerated() {
            let top = labelHeight + r * (Self.tileHeight + labelHeight + margin)
            canvas.text(name, x: margin, y: top + 4, size: 16)
            for c in 0...sizes.count {
                var tile = scene
                if c > 0 { tile.post.glow = Glow(isShown: true, strength: strength, size: sizes[c - 1]) }
                let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                    width: Self.tileWidth, height: Self.tileHeight, samples: Self.samples, scene: tile, debugView: .shaded))
                canvas.image(picture, x: margin + c * (Self.tileWidth + margin), y: top + labelHeight)
            }
        }
        try canvas.pixelImage().writePNG(to: Self.output.appending(path: "glow-sizes.png"))
        print("GLOW SHEET: \(Self.output.path)")
    }
}
