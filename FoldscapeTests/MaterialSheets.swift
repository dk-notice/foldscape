import Foundation
import Testing
@testable import Foldscape

/// Material sheets (step 30a): for each of a few scenes, a grid of small renders with Roughness
/// across and Metal down, to judge how the two sliders look together and to choose material
/// values from. The scenes: the default, the default in Planes coloring with a gold colour
/// (a metal takes the surface colour), Megastructure as it is and in a plain steel colour, and
/// one view from inside a hollow by headlight (`HeadlightSheets.caves`), where a shiny surface
/// mostly reflects the shape itself.
/// Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_MATERIAL_SHEETS=1 scripts/test.sh MaterialSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeMaterials/<scene>.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["MATERIAL_SHEETS"] != nil))
struct MaterialSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeMaterials")
    static let tileWidth = 300, tileHeight = 200, samples = 128
    static let roughnesses = [1.0, 0.99, 0.8, 0.6, 0.4, 0.2, 0.0]
    static let metals = [0.0, 0.5, 1.0]

    /// One plain colour all over, so a metal reads as that metal.
    static func plain(_ colour: SIMD3<Double>, in scene: SceneModel) -> SceneModel {
        var scene = scene
        let linear = ScreenColour.linear(colour)
        scene.material.gradientAmount = 0
        scene.material.dark = linear * 0.7
        scene.material.light = linear
        scene.material.foldAmount = 0
        scene.material.slopeAmount = 0
        return scene
    }

    static func scenes() throws -> [(name: String, scene: SceneModel)] {
        let presets = PresetLibrary.standard.builtInPresets()
        let megastructure = try #require(presets.first { $0.name == "Megastructure" }).scene
        let cave = HeadlightSheets.caves[2]
        var hollow = try #require(presets.first { $0.name == cave.preset }).scene
        hollow.camera.distance *= cave.distance
        hollow.camera.fieldOfView = 60
        hollow.lighting.lights = [.headlight]
        return [("default", SceneModel()), ("gold", plain([1.0, 0.77, 0.34], in: SceneModel())),
                ("megastructure", megastructure), ("megastructure-steel", plain([0.77, 0.78, 0.78], in: megastructure)),
                ("hollow", hollow)]
    }

    @Test func roughnessAndMetal() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let labelHeight = 20, margin = 8
        for (name, base) in try Self.scenes() {
            let canvas = Canvas(width: margin + Self.roughnesses.count * (Self.tileWidth + margin),
                                height: margin + Self.metals.count * (Self.tileHeight + labelHeight + margin))
            for (row, metal) in Self.metals.enumerated() {
                for (column, roughness) in Self.roughnesses.enumerated() {
                    var scene = base
                    scene.material.roughness = roughness
                    scene.material.metal = metal
                    let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                        width: Self.tileWidth, height: Self.tileHeight, samples: Self.samples,
                        scene: scene.clamped(), debugView: .shaded))
                    let x = margin + column * (Self.tileWidth + margin)
                    let top = margin + row * (Self.tileHeight + labelHeight + margin)
                    canvas.text("Roughness \(roughness), Metal \(metal)", x: x, y: top + 2, size: 13)
                    canvas.image(picture, x: x, y: top + labelHeight)
                }
            }
            try canvas.pixelImage().writePNG(to: Self.output.appending(path: "\(name).png"))
        }
        print("MATERIAL SHEETS: \(Self.output.path)")
    }
}
