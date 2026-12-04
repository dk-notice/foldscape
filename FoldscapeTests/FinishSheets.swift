import Foundation
import Testing
@testable import Foldscape

/// A material per color (step 33b): sheets of the looks it gives, to judge whether it is worth
/// having. Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_FINISH_SHEETS=1 scripts/test.sh FinishSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeFinishes/<sheet>.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["FINISH_SHEETS"] != nil))
struct FinishSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeFinishes")
    static let tileWidth = 360, tileHeight = 240

    typealias Look = (label: String, change: (inout SceneModel) -> Void)

    /// One sheet: `bases` down, `looks` across.
    static func sheet(_ name: String, bases: [(String, SceneModel)], looks: [Look], samples: Int) throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let labelHeight = 20, margin = 8
        let canvas = Canvas(width: margin + looks.count * (Self.tileWidth + margin),
                            height: margin + bases.count * (Self.tileHeight + labelHeight + margin))
        for (row, base) in bases.enumerated() {
            for (column, look) in looks.enumerated() {
                var scene = base.1
                look.change(&scene)
                let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                    width: Self.tileWidth, height: Self.tileHeight, samples: samples,
                    scene: scene.clamped(), debugView: .shaded))
                let x = margin + column * (Self.tileWidth + margin)
                let top = margin + row * (Self.tileHeight + labelHeight + margin)
                canvas.text("\(base.0): \(look.label)", x: x, y: top + 2, size: 12)
                canvas.image(picture, x: x, y: top + labelHeight)
            }
        }
        try canvas.pixelImage().writePNG(to: Self.output.appending(path: "\(name).png"))
        print("FINISH SHEETS: \(Self.output.path)")
    }

    static func megastructure() throws -> SceneModel {
        try #require(PresetLibrary.standard.builtInPresets().first { $0.name == "Megastructure" }).scene
    }

    static func planes(_ scene: SceneModel) -> SceneModel {
        var scene = scene
        scene.material.gradientAmount = 0
        scene.material.foldAmount = 1
        return scene
    }

    /// Which plane colors show: each plane alone in polished metal, the rest matte.
    @Test func eachPlane() throws {
        var close = SceneModel()
        close.camera.distance *= 0.45
        let bases = [("Default", Self.planes(SceneModel())), ("Close", Self.planes(close)),
                     ("Megastructure", Self.planes(try Self.megastructure()))]
        let looks: [Look] = (0..<Material.planeColourCount).map { plane in
            ("plane \(plane) metal", { scene in
                scene.material.finishPerColour = true
                scene.material.planeFinishes[plane] = Finish(roughness: 0.2, metal: 1)
            })
        }
        try Self.sheet("each-plane", bases: bases, looks: looks, samples: 48)
    }
}
