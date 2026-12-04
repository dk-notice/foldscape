import Foundation
import Testing
@testable import Foldscape

/// Every built-in preset in its own look (Planes coloring: they predate the gradient) beside the
/// same preset with Gradient coloring in the default colors, for the owner to choose which, if
/// any, should switch (step 27a). Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_PRESET_SHEETS=1 scripts/test.sh PresetColoringSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapePresets/preset-coloring.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["PRESET_SHEETS"] != nil))
struct PresetColoringSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapePresets")
    static let tileWidth = 360, tileHeight = 240, samples = 128, pairsPerRow = 3

    @Test func coloringSheet() throws {
        let presets = PresetLibrary.standard.builtInPresets()
        #expect(presets.isEmpty == false)
        let labelHeight = 26, margin = 10, gap = 30
        let pairWidth = 2 * Self.tileWidth + margin
        let rows = (presets.count + Self.pairsPerRow - 1) / Self.pairsPerRow
        let canvas = Canvas(width: margin + Self.pairsPerRow * (pairWidth + gap),
                            height: margin + rows * (Self.tileHeight + labelHeight + margin))
        for (i, preset) in presets.enumerated() {
            let left = margin + (i % Self.pairsPerRow) * (pairWidth + gap)
            let top = margin + (i / Self.pairsPerRow) * (Self.tileHeight + labelHeight + margin)
            var gradient = preset.scene
            gradient.material.gradientAmount = 1
            canvas.text(preset.name, x: left, y: top + 4, size: 16)
            canvas.text("Gradient", x: left + Self.tileWidth + margin, y: top + 4, size: 16)
            for (c, scene) in [preset.scene, gradient].enumerated() {
                let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                    width: Self.tileWidth, height: Self.tileHeight, samples: Self.samples, scene: scene, debugView: .shaded))
                canvas.image(picture, x: left + c * (Self.tileWidth + margin), y: top + labelHeight)
            }
        }
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        try canvas.pixelImage().writePNG(to: Self.output.appending(path: "preset-coloring.png"))
        print("PRESET SHEET: \(Self.output.path)")
    }
}
