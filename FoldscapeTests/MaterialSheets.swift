import Foundation
import Testing
@testable import Foldscape

/// Material sheets (step 30a): for each of a few scenes, a grid of small renders with Roughness
/// across and Metal down, to judge how the two sliders look together and to choose material
/// values from. The scenes: the default, the default in Planes coloring with a gold colour
/// (a metal takes the surface colour), Megastructure as it is and in a plain steel colour, and
/// one view from inside a hollow by headlight (`HeadlightSheets.caves`), where a shiny surface
/// mostly reflects the shape itself.
/// Two more sheets judge a clear coat (step 32) over matte, satin and rough metal surfaces
/// (`coatBases()`): `coat.png` (Coat across) and `coat-roughness.png` (Coat roughness across).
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

    /// The surfaces a clear coat is judged over (step 32): matte (once close up), satin, a rough metal.
    static func coatBases() throws -> [(name: String, scene: SceneModel)] {
        let scenes = try Self.scenes()
        func base(_ index: Int, _ label: String, roughness: Double, metal: Double) -> (name: String, scene: SceneModel) {
            var scene = scenes[index].scene
            scene.material.roughness = roughness
            scene.material.metal = metal
            return (label, scene)
        }
        var close = base(0, "Close, matte", roughness: 1, metal: 0)
        close.scene.camera.distance *= 0.45
        return [close, base(0, "Default, matte", roughness: 1, metal: 0), base(0, "Default, Roughness 0.5", roughness: 0.5, metal: 0),
                base(1, "Gold, Roughness 0.5, Metal 1", roughness: 0.5, metal: 1),
                base(2, "Megastructure, matte", roughness: 1, metal: 0),
                base(3, "Steel, Roughness 0.5, Metal 1", roughness: 0.5, metal: 1)]
    }

    /// One sheet: the bases down, `columns` across, each a label and a change to the scene.
    static func sheet(_ name: String, columns: [(label: String, change: (inout SceneModel) -> Void)]) throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let labelHeight = 20, margin = 8
        let bases = try Self.coatBases()
        let canvas = Canvas(width: margin + columns.count * (Self.tileWidth + margin),
                            height: margin + bases.count * (Self.tileHeight + labelHeight + margin))
        for (row, base) in bases.enumerated() {
            for (column, choice) in columns.enumerated() {
                var scene = base.scene
                choice.change(&scene)
                let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                    width: Self.tileWidth, height: Self.tileHeight, samples: 256,
                    scene: scene.clamped(), debugView: .shaded))
                let x = margin + column * (Self.tileWidth + margin)
                let top = margin + row * (Self.tileHeight + labelHeight + margin)
                canvas.text("\(base.name): \(choice.label)", x: x, y: top + 2, size: 12)
                canvas.image(picture, x: x, y: top + labelHeight)
            }
        }
        try canvas.pixelImage().writePNG(to: Self.output.appending(path: "\(name).png"))
        print("MATERIAL SHEETS: \(Self.output.path)")
    }

    /// Coat across, the bases down (step 32).
    @Test func coat() throws {
        try Self.sheet("coat", columns: [0, 0.5, 1].map { coat in
            ("Coat \(coat)", { $0.material.coat = coat })
        })
    }

    /// A material ball: the fractal at 0 iterations is its bare base shape, here a box rounded
    /// by `rounding` of its half-side `size` (fully rounded is a sphere), standing on a matte
    /// grey ground, in one plain red so a colorless shine and a metal's colored one tell apart.
    static func ball(size: Double, rounding: Double) -> SceneModel {
        var scene = plain([0.65, 0.30, 0.25], in: SceneModel())
        scene.fractal.iterations = 0
        scene.fractal.shape = BaseShape(size: size, rounding: rounding)
        scene.ground.isShown = true
        scene.ground.height = -size
        scene.camera.target = [0, -0.2, 0]
        scene.camera.distance = 4.2
        return scene
    }

    /// Every entry of the Material menu across (step 33a), Chalk (matte) first to compare; a
    /// sphere, a rounded cube (`ball`) and the default fractal seen close down.
    @Test func presets() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let labelHeight = 20, margin = 8
        var close = SceneModel()
        close.camera.distance *= 0.45
        let bases = [("Sphere", Self.ball(size: 1, rounding: 1)), ("Rounded cube", Self.ball(size: 0.8, rounding: 0.2)),
                     ("Close", close)]
        let columns = MaterialPreset.all  // Chalk, the matte look, first
        let canvas = Canvas(width: margin + columns.count * (Self.tileWidth + margin),
                            height: margin + bases.count * (Self.tileHeight + labelHeight + margin))
        for (row, base) in bases.enumerated() {
            for (column, preset) in columns.enumerated() {
                var scene = base.1
                scene.material = scene.material.applying(preset)
                let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                    width: Self.tileWidth, height: Self.tileHeight, samples: 256,
                    scene: scene.clamped(), debugView: .shaded))
                let x = margin + column * (Self.tileWidth + margin)
                let top = margin + row * (Self.tileHeight + labelHeight + margin)
                canvas.text("\(base.0): \(preset.name)", x: x, y: top + 2, size: 12)
                canvas.image(picture, x: x, y: top + labelHeight)
            }
        }
        try canvas.pixelImage().writePNG(to: Self.output.appending(path: "presets.png"))
        print("MATERIAL SHEETS: \(Self.output.path)")
    }

    /// Coat roughness across under a full coat, the bases down (step 32).
    @Test func coatRoughness() throws {
        try Self.sheet("coat-roughness", columns: [0, 0.1, 0.2, 0.4, 0.7].map { roughness in
            ("Coat roughness \(roughness)", { $0.material.coat = 1; $0.material.coatRoughness = roughness })
        })
    }
}
